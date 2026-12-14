import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/layout/foldable_layout_metrics.dart';
import 'package:ui_kit/src/layout/gf_adaptive_split_view.dart';
import 'package:ui_kit/src/theme/gf_theme.dart';
import 'package:ui_kit/src/theme/gf_theme_data.dart';

import '../helpers.dart';

void main() {
  testWidgets('Duo rail and SafeArea consume the same edge only once', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(951, 669);
    addTearDown(tester.view.reset);
    for (final edge in GfVerticalBarEdge.values) {
      final leading = edge == GfVerticalBarEdge.leading;
      final safe = EdgeInsets.only(
        left: leading ? 84 : 0,
        right: leading ? 0 : 84,
        bottom: 20,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(951, 669),
              padding: safe,
              viewPadding: safe,
            ),
            child: GfAdaptiveSplitView(
              metrics: FoldableLayoutMetrics.resolve(
                size: const Size(951, 669),
                safeArea: safe,
                userRailEdgeOverride: edge,
              ),
              master: const SafeArea(
                child: SizedBox.expand(key: Key('directory')),
              ),
              detail: const SafeArea(
                child: SizedBox.expand(key: Key('reader')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final master = tester.getRect(find.byKey(const Key('directory')));
      final detail = tester.getRect(find.byKey(const Key('reader')));
      expect(master.left, leading ? 88 : 0);
      expect(master.right, closeTo(detail.left, .01));
      expect(detail.right, leading ? 951 : 863);
      expect(detail.bottom, 649);
    }
  });

  testWidgets('Duo unfolding never presents a squeezed detail column', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1100);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        home: const GfAdaptiveSplitView(
          master: SizedBox.expand(),
          detail: SizedBox.expand(key: Key('reader')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(951, 669);
    await tester.pump();
    expect(
      tester.getSize(find.byKey(const Key('reader'))).width,
      greaterThanOrEqualTo(340),
    );
    await tester.pumpAndSettle();
  });

  group('GfSplitGeometry presets and hinge avoidance', () {
    test('resolves all 6 PRD presets accurately on DuoInnerLandscape (951x669)', () {
      final metrics = FoldableLayoutMetrics.resolve(size: const Size(951, 669));

      for (final entry in <(GfSplitPreset, double)>[
        (GfSplitPreset.forum, 951 * 0.355),
        (GfSplitPreset.chat, 951 * 0.355),
        (GfSplitPreset.schedule, 951 * 0.560),
        (GfSplitPreset.wiki, 951 * 0.280),
        (GfSplitPreset.search, 951 * 0.320),
        (GfSplitPreset.publish, 951 * 0.460),
      ]) {
        final geometry = GfSplitGeometry.resolve(
          totalWidth: 951,
          metrics: metrics,
          preset: entry.$1,
        );
        expect(geometry.isSplit, isTrue, reason: '${entry.$1}');
        expect(
          geometry.masterWidth,
          closeTo(entry.$2, 0.01),
          reason: '${entry.$1} masterWidth',
        );
        expect(geometry.trailingRailPadding, 88.0);
        expect(geometry.leadingRailPadding, 0.0);
        expect(
          geometry.masterWidth + geometry.detailWidth + geometry.hingeGapWidth,
          closeTo(951, 0.01),
        );
      }
    });

    test('an active Duo division separates content in every split preset', () {
      const size = Size(951, 669);
      const fold = Rect.fromLTRB(455.5, 0, 495.5, 669);
      for (final leading in [false, true]) {
        final safe = EdgeInsets.only(
          left: leading ? 84 : 0,
          right: leading ? 0 : 84,
        );
        final native = GfNativeWindowSnapshot(
          size: size,
          safeArea: safe,
          verticalBarEdge: leading
              ? GfVerticalBarEdge.leading
              : GfVerticalBarEdge.trailing,
          divisionRects: const [fold],
          userInterfaceIdiom: GfUserInterfaceIdiom.phone,
        );
        for (final inSafeArea in [false, true]) {
          // Home owns the rail. Login/search are pushed inside SafeArea.
          final width = size.width - (inSafeArea ? safe.horizontal : 0);
          final offset = inSafeArea ? safe.left : 0.0;
          final metrics = FoldableLayoutMetrics.resolve(
            size: Size(width, 420),
            nativeWindow: native,
          );
          for (final preset in GfSplitPreset.values) {
            final geometry = GfSplitGeometry.resolve(
              totalWidth: width,
              metrics: metrics,
              preset: preset,
              reserveRailSpace: !inSafeArea,
            );
            expect(
              offset + geometry.masterWidth,
              fold.left,
              reason: '$preset, $safe, $width',
            );
            expect(offset + width - geometry.detailWidth, fold.right);
            expect(geometry.hingeGapWidth, fold.width);
            expect(
              geometry.masterWidth - geometry.leadingRailPadding,
              greaterThanOrEqualTo(preset.minMasterWidth),
            );
            expect(
              geometry.detailWidth - geometry.trailingRailPadding,
              greaterThanOrEqualTo(preset.minDetailWidth),
            );
          }
        }
      }
    });

    test('nudges only a colliding seam for a Flutter fold feature', () {
      const hinge = Rect.fromLTWH(468, 0, 15, 669);
      final metricsWithHinge = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        displayFeatures: const [
          DisplayFeature(
            bounds: hinge,
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureHalfOpened,
          ),
        ],
      );

      // Asymmetric forum preset (35.5% = 337.6) naturally clears the center hinge.
      final forumGeo = GfSplitGeometry.resolve(
        totalWidth: 951,
        metrics: metricsWithHinge,
        preset: GfSplitPreset.forum,
      );
      expect(forumGeo.alignedToHinge, isFalse);
      expect(forumGeo.dividerX, lessThan(hinge.left));

      // A 50% seam (475.5) lands right inside [468, 483] and must nudge clear.
      final collidingGeo = GfSplitGeometry.resolve(
        totalWidth: 951,
        metrics: metricsWithHinge,
        preset: GfSplitPreset.publish,
        masterFractionOverride: 0.50,
        hingeClearance: 12.0,
      );
      expect(collidingGeo.alignedToHinge, isTrue);
      final bool clearOnLeft = collidingGeo.dividerX <= hinge.left - 12.0;
      final bool clearOnRight = collidingGeo.dividerX >= hinge.right + 12.0;
      expect(
        clearOnLeft || clearOnRight,
        isTrue,
        reason:
            'dividerX (${collidingGeo.dividerX}) must stay clear of hinge $hinge',
      );
    });

    test('uses hinge gap when a wide hinge leaves no single-side fit', () {
      const wideHinge = Rect.fromLTWH(290, 0, 200, 669);
      final metrics = FoldableLayoutMetrics.resolve(
        size: const Size(840, 669),
        nativeWindow: const GfNativeWindowSnapshot(
          size: Size(840, 669),
          safeArea: EdgeInsets.zero,
          divisionRects: <Rect>[wideHinge],
        ),
      );

      final geometry = GfSplitGeometry.resolve(
        totalWidth: 840,
        metrics: metrics,
        preset: GfSplitPreset.publish,
        masterFractionOverride: 0.48,
        hingeClearance: 12.0,
      );
      expect(geometry.alignedToHinge, isTrue);
      expect(geometry.hingeGapWidth, greaterThanOrEqualTo(wideHinge.width));
      expect(geometry.masterWidth, lessThanOrEqualTo(wideHinge.left));
      expect(
        geometry.masterWidth + geometry.hingeGapWidth,
        greaterThanOrEqualTo(wideHinge.right),
      );
    });
  });

  group('GfAdaptiveSplitView widget behavior', () {
    testWidgets('collapses to single pane on CompactSlab, DuoCover, and DuoInnerPortrait', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      for (final size in const <Size>[
        Size(390, 844),
        Size(466, 678),
        Size(669, 951),
      ]) {
        tester.view.physicalSize = size;
        late GfAdaptiveSplitPaneScope scope;

        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(Brightness.light),
            home: GfAdaptiveSplitView(
              master: Builder(
                builder: (BuildContext context) {
                  scope = GfAdaptiveSplitPaneScope.maybeOf(context)!;
                  return const SizedBox.expand(key: Key('master'));
                },
              ),
              detail: const SizedBox.expand(key: Key('detail')),
              railSlot: const SizedBox.expand(key: Key('rail')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(scope.isSplit, isFalse, reason: '$size');
        expect(scope.role, GfSplitPaneRole.single);
        expect(find.byKey(const Key('master')), findsOneWidget);
        expect(find.byKey(const Key('detail')), findsNothing);
        expect(find.byKey(GfAdaptiveSplitView.dividerKey), findsNothing);
        expect(find.byKey(GfAdaptiveSplitView.railSlotKey), findsNothing);
      }

      // showDetailOnSinglePane switches to detail cleanly.
      tester.view.physicalSize = const Size(466, 678);
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: const GfAdaptiveSplitView(
            showDetailOnSinglePane: true,
            master: SizedBox.expand(key: Key('master')),
            detail: SizedBox.expand(key: Key('detail')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail')), findsOneWidget);
      expect(find.byKey(const Key('master')), findsNothing);
    });

    for (final showDetail in [false, true]) {
      testWidgets('one pane clears the active fold (detail: $showDetail)', (
        tester,
      ) async {
        const size = Size(951, 669);
        const gap = Rect.fromLTRB(455.5, 0, 495.5, 669);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        // Large text can turn off the split without changing the window.
        // A shell may already have applied the system safe area.
        Future<void> render(EdgeInsets safe, bool consumed, bool folded) async {
          final applied = consumed ? safe : EdgeInsets.zero;
          final remaining = consumed ? EdgeInsets.zero : safe;
          await tester.pumpWidget(
            MaterialApp(
              theme: gfThemeData(Brightness.light),
              home: Material(
                child: Padding(
                  padding: applied,
                  child: MediaQuery(
                    data: MediaQueryData(
                      size: Size(size.width - applied.horizontal, size.height),
                      padding: remaining,
                      viewPadding: remaining,
                    ),
                    child: GfAdaptiveSplitView(
                      metrics: FoldableLayoutMetrics.resolve(
                        size: const Size(720, 669),
                        textScale: 2,
                        nativeWindow: GfNativeWindowSnapshot(
                          size: size,
                          safeArea: safe,
                          divisionRects: folded ? const [gap] : const [],
                        ),
                      ),
                      showDetailOnSinglePane: showDetail,
                      master: const SafeArea(child: TextField()),
                      detail: const SafeArea(child: TextField()),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        const right = EdgeInsets.only(right: 84);
        const left = EdgeInsets.only(left: 84);
        await render(right, false, false);
        final field = find.byType(EditableText);
        await tester.enterText(field, 'reader');
        final editor = tester.state<EditableTextState>(field);
        const selection = TextSelection.collapsed(offset: 3);
        editor.widget.controller.selection = selection;
        for (final safe in [right, left]) {
          for (final consumed in [false, true]) {
            await render(safe, consumed, true);
            final box = tester.getRect(find.byType(TextField));
            expect(box.left, safe == right ? 0 : gap.right);
            expect(box.right, safe == right ? gap.left : size.width);
            expect(tester.state<EditableTextState>(field), same(editor));
            expect(editor.widget.focusNode.hasPrimaryFocus, isTrue);
            expect(editor.widget.controller.selection, selection);
            expect(tester.testTextInput.isVisible, isTrue);
          }
        }
        await render(right, false, false);
        expect(tester.getRect(find.byType(TextField)).width, 867);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('adding the hinge gap keeps a live detail input mounted', (
      tester,
    ) async {
      const size = Size(951, 669);
      const fold = Rect.fromLTRB(455.5, 0, 495.5, 669);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);

      Future<void> render({required bool folded}) => tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Material(
            child: GfAdaptiveSplitView(
              metrics: FoldableLayoutMetrics.resolve(
                size: size,
                nativeWindow: GfNativeWindowSnapshot(
                  size: size,
                  safeArea: EdgeInsets.zero,
                  divisionRects: folded ? const [fold] : const [],
                ),
              ),
              master: const SizedBox.expand(),
              detail: const TextField(),
            ),
          ),
        ),
      );

      await render(folded: false);
      final field = find.byType(EditableText);
      await tester.enterText(field, 'reader');
      final editor = tester.state<EditableTextState>(field);
      const selection = TextSelection.collapsed(offset: 3);
      editor.widget.controller.selection = selection;
      for (final folded in [true, false]) {
        await render(folded: folded);
        final master = tester.getRect(
          find.byKey(GfAdaptiveSplitView.masterPaneKey),
        );
        final detail = tester.getRect(
          find.byKey(GfAdaptiveSplitView.detailPaneKey),
        );
        // A single frame of animated overlap is visible during a live fold.
        expect(master.right, folded ? fold.left : closeTo(951 * .355, .01));
        expect(detail.left, folded ? fold.right : master.right);
        expect(tester.state<EditableTextState>(field), same(editor));
        expect(editor.widget.focusNode.hasPrimaryFocus, isTrue);
        expect(editor.widget.controller.selection, selection);
        expect(tester.testTextInput.isVisible, isTrue);
      }
    });

    testWidgets(
      'folding with a selected detail preserves the master scroll position',
      (tester) async {
        const listKey = Key('directory-list');
        final controller = ScrollController();
        addTearDown(controller.dispose);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(951, 669);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(Brightness.light),
            home: GfAdaptiveSplitView(
              showDetailOnSinglePane: true,
              master: ListView.builder(
                key: listKey,
                controller: controller,
                itemExtent: 56,
                itemCount: 100,
                itemBuilder: (_, index) => Text('Conversation $index'),
              ),
              detail: const Text('Selected conversation'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        controller.jumpTo(450);
        await tester.pumpAndSettle();
        final position = controller.position;

        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(find.byKey(listKey), findsNothing);
        expect(find.text('Selected conversation'), findsOneWidget);
        expect(controller.position, same(position));

        tester.view.physicalSize = const Size(951, 669);
        await tester.pumpAndSettle();
        expect(find.byKey(listKey), findsOneWidget);
        expect(controller.offset, 450);
      },
    );

    testWidgets(
      'renders 3-zone split with tonal separation, 1-physical-px divider, and trailing rail',
      (tester) async {
        await forEachBrightness(tester, (tester, brightness) async {
          tester.view.devicePixelRatio = 3;
          tester.view.physicalSize = const Size(951 * 3, 669 * 3);
          addTearDown(tester.view.reset);

          late EdgeInsets masterRailPadding;
          late EdgeInsets detailRailPadding;
          late BuildContext capturedContext;

          await tester.pumpWidget(
            MaterialApp(
              theme: gfThemeData(brightness),
              home: GfAdaptiveSplitView(
                preset: GfSplitPreset.forum,
                master: Builder(
                  builder: (BuildContext context) {
                    capturedContext = context;
                    masterRailPadding = GfAdaptiveSplitPaneScope.railPaddingOf(
                      context,
                    );
                    return const SizedBox.expand(key: Key('master-body'));
                  },
                ),
                detail: Builder(
                  builder: (BuildContext context) {
                    detailRailPadding = GfAdaptiveSplitPaneScope.railPaddingOf(
                      context,
                    );
                    return const SizedBox.expand(key: Key('detail-body'));
                  },
                ),
                railSlot: const SizedBox.expand(key: Key('thumb-rail')),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final colors = GfTheme.colorsOf(capturedContext);
          final masterRect = tester.getRect(
            find.byKey(GfAdaptiveSplitView.masterPaneKey),
          );
          final detailPaneRect = tester.getRect(
            find.byKey(GfAdaptiveSplitView.detailPaneKey),
          );
          final detailBodyRect = tester.getRect(
            find.byKey(const Key('detail-body')),
          );
          final dividerRect = tester.getRect(
            find.byKey(GfAdaptiveSplitView.dividerKey),
          );
          final railRect = tester.getRect(
            find.byKey(GfAdaptiveSplitView.railSlotKey),
          );

          expect(masterRect.width, closeTo(951 * 0.355, 0.5));
          // Detail canvas runs full bleed to the physical right edge (951),
          // while detail content reserves 88dp on the right for the thumb rail.
          expect(detailPaneRect.right, closeTo(951, 0.5));
          expect(detailBodyRect.right, closeTo(951 - 88, 0.5));
          expect(masterRailPadding, EdgeInsets.zero);
          expect(detailRailPadding, const EdgeInsets.only(right: 88));
          expect(railRect, const Rect.fromLTWH(951 - 88, 0, 88, 669));

          // Strictly 1 physical pixel divider (`1 / 3` at 3x DPR).
          expect(dividerRect.width, closeTo(1 / 3, 0.01));
          expect(dividerRect.left, closeTo(masterRect.right, 0.5));

          // Subtle tonal separation: base100 master vs canvasGrouped detail.
          final detailBg = tester
              .widget<ColoredBox>(find.byKey(GfAdaptiveSplitView.detailPaneKey))
              .color;
          expect(detailBg, colors.canvasGrouped);
          final masterContainer = tester.widget<AnimatedContainer>(
            find.byKey(GfAdaptiveSplitView.masterPaneKey),
          );
          expect(
            (masterContainer.decoration as BoxDecoration?)?.color,
            colors.base100,
          );
        });
      },
    );

    testWidgets('mirrors railSlot and railPadding when railEdge is leading', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      final leadingMetrics = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        userRailEdgeOverride: GfVerticalBarEdge.leading,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: GfAdaptiveSplitView(
            metrics: leadingMetrics,
            preset: GfSplitPreset.chat,
            master: const SizedBox.expand(key: Key('master-body')),
            detail: const SizedBox.expand(key: Key('detail-body')),
            railSlot: const SizedBox.expand(key: Key('thumb-rail')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final railRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.railSlotKey),
      );
      final masterBodyRect = tester.getRect(
        find.byKey(const Key('master-body')),
      );
      final detailBodyRect = tester.getRect(
        find.byKey(const Key('detail-body')),
      );

      expect(railRect, const Rect.fromLTWH(0, 0, 88, 669));
      expect(masterBodyRect.left, closeTo(88, 0.5));
      expect(detailBodyRect.right, closeTo(951, 0.5));
    });

    testWidgets('animates width transitions smoothly and honors Reduce Motion', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      Widget buildApp({
        required GfSplitPreset preset,
        required bool disableAnimations,
      }) {
        return MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(951, 669),
              disableAnimations: disableAnimations,
            ),
            child: GfAdaptiveSplitView(
              preset: preset,
              master: const SizedBox.expand(),
              detail: const SizedBox.expand(),
            ),
          ),
        );
      }

      // With fluid motion enabled: mid-transition width lies strictly between presets.
      await tester.pumpWidget(
        buildApp(preset: GfSplitPreset.forum, disableAnimations: false),
      );
      await tester.pumpAndSettle();
      final startWidth = tester
          .getSize(find.byKey(GfAdaptiveSplitView.masterPaneKey))
          .width;

      await tester.pumpWidget(
        buildApp(preset: GfSplitPreset.schedule, disableAnimations: false),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final midWidth = tester
          .getSize(find.byKey(GfAdaptiveSplitView.masterPaneKey))
          .width;
      expect(midWidth, greaterThan(startWidth));
      expect(midWidth, lessThan(951 * 0.560));

      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(GfAdaptiveSplitView.masterPaneKey)).width,
        closeTo(951 * 0.560, 0.5),
      );

      // With Reduce Motion enabled: width updates immediately on first frame.
      await tester.pumpWidget(
        buildApp(preset: GfSplitPreset.wiki, disableAnimations: true),
      );
      await tester.pump();
      expect(
        tester.getSize(find.byKey(GfAdaptiveSplitView.masterPaneKey)).width,
        closeTo(951 * 0.280, 0.5),
      );
    });

    testWidgets('nudges the rendered divider clear of a Flutter fold feature', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      const hinge = Rect.fromLTWH(468, 0, 15, 669);
      final metrics = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        displayFeatures: const [
          DisplayFeature(
            bounds: hinge,
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureHalfOpened,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: GfAdaptiveSplitView(
            metrics: metrics,
            preset: GfSplitPreset.publish,
            masterFractionOverride: 0.50,
            master: const SizedBox.expand(),
            detail: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dividerRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.dividerKey),
      );
      expect(
        dividerRect.overlaps(hinge),
        isFalse,
        reason: 'Rendered divider $dividerRect must never overlap hinge $hinge',
      );
    });
  });
}
