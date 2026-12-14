import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/components/gf_glass_icon_button.dart';
import 'package:ui_kit/src/components/surfaces/gf_app_bar.dart';
import 'package:ui_kit/src/components/surfaces/gf_scroll_edge_blur.dart';
import 'package:ui_kit/src/layout/foldable_layout_metrics.dart';
import 'package:ui_kit/src/layout/gf_adaptive_split_view.dart';
import 'package:ui_kit/src/theme/gf_theme_data.dart';

import '../helpers.dart';

void main() {
  testWidgets('a preview notice has already paid the full portrait HUD inset', (
    tester,
  ) async {
    const size = Size(669, 951);
    const safe = EdgeInsets.only(top: 82, bottom: 34);
    const media = MediaQueryData(size: size, padding: safe, viewPadding: safe);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        home: FoldableLayoutScope(
          metrics: FoldableLayoutMetrics.resolve(
            size: size,
            safeArea: safe,
            nativeWindow: const GfNativeWindowSnapshot(
              size: size,
              safeArea: safe,
              userInterfaceIdiom: GfUserInterfaceIdiom.phone,
              occlusionRects: [Rect.fromLTWH(525, 0, 144, 82)],
            ),
          ),
          child: MediaQuery(
            data: media.removePadding(removeTop: true),
            child: const Scaffold(
              appBar: GfAppBar(
                title: Text('Login'),
                actions: [Icon(Icons.language)],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(GfAppBar.radialHudClearanceKey), findsNothing);
  });

  testWidgets('the horizontal status strip never consumes toolbar width', (
    tester,
  ) async {
    // Both rectangles are present together on the unfolded iOS simulator.
    const size = Size(951, 669);
    const padding = EdgeInsets.only(right: 84, bottom: 34);
    final metrics = FoldableLayoutMetrics.resolve(
      size: size,
      safeArea: padding,
      nativeWindow: const GfNativeWindowSnapshot(
        size: size,
        safeArea: padding,
        occlusionRects: [
          Rect.fromLTWH(867, 0, 84, 124),
          Rect.fromLTWH(0, 0, 951, 2),
        ],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: FoldableLayoutScope(
          metrics: metrics,
          child: const MediaQuery(
            data: MediaQueryData(size: size, padding: padding),
            child: Scaffold(
              appBar: GfAppBar(
                title: Text('Login'),
                actions: [Icon(Icons.sunny)],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(GfAppBar.radialHudClearanceKey), findsNothing);
    expect(
      metrics.radialHudTopRightInset,
      FoldableLayoutMetrics.sideThumbRailCorridorWidth,
    );
  });

  for (final left in [false, true]) {
    final side = left ? 'left' : 'right';
    testWidgets('landscape $side inset needs no portrait HUD margin', (
      tester,
    ) async {
      const size = Size(678, 466);
      final padding = left
          ? const EdgeInsets.only(left: 84, bottom: 34)
          : const EdgeInsets.only(right: 84, bottom: 34);
      final metrics = FoldableLayoutMetrics.resolve(
        size: size,
        safeArea: padding,
        nativeWindow: GfNativeWindowSnapshot(
          size: size,
          safeArea: padding,
          userInterfaceIdiom: GfUserInterfaceIdiom.phone,
          occlusionRects: [Rect.fromLTWH(left ? 0 : 594, 0, 84, 82)],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: FoldableLayoutScope(
            metrics: metrics,
            child: MediaQuery(
              data: MediaQueryData(size: size, padding: padding),
              child: const Scaffold(
                appBar: GfAppBar(
                  title: Text('Schedule'),
                  actions: [Icon(Icons.share)],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(GfAppBar.radialHudClearanceKey), findsNothing);
      expect(metrics.radialHudTopRightInset, padding.right);
    });
  }

  testWidgets('cover toolbar does not reserve a previously removed HUD', (
    tester,
  ) async {
    const size = Size(466, 678);
    const safeArea = EdgeInsets.only(right: 84);
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        home: FoldableLayoutScope(
          metrics: FoldableLayoutMetrics.resolve(
            size: size,
            safeArea: safeArea,
            nativeWindow: const GfNativeWindowSnapshot(
              size: size,
              safeArea: safeArea,
              occlusionRects: [Rect.fromLTWH(392, 0, 74, 108)],
              userInterfaceIdiom: GfUserInterfaceIdiom.phone,
            ),
          ),
          child: const MediaQuery(
            data: MediaQueryData(size: Size(382, 678)),
            child: Scaffold(
              appBar: GfAppBar(
                title: Text('Home'),
                actions: [Icon(Icons.search)],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(GfAppBar.radialHudClearanceKey), findsNothing);
  });

  testWidgets('Duo and phone actions ignore already-cleared status bars', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final size in [const Size(402, 874), const Size(669, 951)]) {
      tester.view.physicalSize = size;
      tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
        top: 62,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: FoldableLayoutScope(
            metrics: FoldableLayoutMetrics.resolve(
              size: size,
              safeArea: const EdgeInsets.only(top: 62),
              nativeWindow: GfNativeWindowSnapshot(
                size: size,
                safeArea: const EdgeInsets.only(top: 62),
                occlusionRects: [Rect.fromLTWH(0, 0, size.width, 62)],
                userInterfaceIdiom: GfUserInterfaceIdiom.phone,
              ),
            ),
            child: const Scaffold(
              appBar: GfAppBar(
                title: Text('Account'),
                actions: [Icon(Icons.more_horiz)],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(GfAppBar.radialHudClearanceKey), findsNothing);
    }
  });

  testWidgets(
    'GfAppBar renders floatingGlass soft edge blur and detached circular glass back orb',
    (tester) async {
      await forEachBrightness(tester, (tester, brightness) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(brightness),
            home: Builder(
              builder: (BuildContext context) {
                return Scaffold(
                  body: TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            extendBodyBehindAppBar: true,
                            appBar: GfAppBar(
                              title: const Text('帖子详情'),
                              actions: <Widget>[
                                GfGlassIconButton.regular(
                                  symbol: 'ellipsis',
                                  tooltip: 'More',
                                  onPressed: () {},
                                ),
                              ],
                            ),
                            body: const SizedBox.expand(),
                          ),
                        ),
                      );
                    },
                    child: const Text('Push'),
                  ),
                );
              },
            ),
          ),
        );

        await tester.tap(find.text('Push'));
        await tester.pumpAndSettle();

        final AppBar appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, Colors.transparent);

        final GfScrollEdgeBlur edgeBlur = tester.widget<GfScrollEdgeBlur>(
          find.byKey(GfAppBar.scrollEdgeKey),
        );
        expect(edgeBlur.style, GfScrollEdgeStyle.soft);
        expect(find.byKey(GfAppBar.backButtonKey), findsOneWidget);
        expect(find.byTooltip('More'), findsOneWidget);

        // Tapping the circular glass back orb pops cleanly back to root.
        await tester.tap(find.byKey(GfAppBar.backButtonKey));
        await tester.pumpAndSettle();
        expect(find.text('Push'), findsOneWidget);
      });
    },
  );

  testWidgets('GfAppBar supports hardEdge and legacy solid styles', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        home: const Scaffold(
          appBar: GfAppBar(title: Text('排课表'), style: GfAppBarStyle.hardEdge),
        ),
      ),
    );
    expect(
      tester.widget<GfScrollEdgeBlur>(find.byKey(GfAppBar.scrollEdgeKey)).style,
      GfScrollEdgeStyle.hard,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        home: const Scaffold(
          appBar: GfAppBar(title: Text('Legacy'), style: GfAppBarStyle.solid),
        ),
      ),
    );
    expect(find.byKey(GfAppBar.scrollEdgeKey), findsNothing);
    expect(
      tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
      isNot(Colors.transparent),
    );
  });

  testWidgets(
    'automatically clears Duo horizontal radial HUD on DuoInnerPortrait without double-padding split panes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(669, 951);
      addTearDown(tester.view.reset);

      final portraitMetrics = FoldableLayoutMetrics.resolve(
        size: const Size(669, 951),
        nativeWindow: const GfNativeWindowSnapshot(
          size: Size(669, 951),
          safeArea: EdgeInsets.only(top: 24),
          occlusionRects: <Rect>[Rect.fromLTWH(519, 0, 150, 44)],
          userInterfaceIdiom: GfUserInterfaceIdiom.phone,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: FoldableLayoutScope(
            metrics: portraitMetrics,
            child: Scaffold(
              appBar: GfAppBar(
                title: const Text('对话'),
                actions: <Widget>[
                  GfGlassIconButton.regular(
                    key: const Key('more-orb'),
                    symbol: 'ellipsis',
                    tooltip: 'More',
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Action orb clears the 150pt top-right horizontal radial HUD.
      expect(find.byKey(GfAppBar.radialHudClearanceKey), findsOneWidget);
      expect(
        tester.getRect(find.byKey(const Key('more-orb'))).right,
        lessThanOrEqualTo(669 - 150),
      );

      // Inside a GfAdaptiveSplitView on DuoInnerLandscape (951x669):
      // master pane gets NO false right clearance; detail pane already padded
      // 88dp by GfAdaptiveSplitView gets NO double clearance.
      tester.view.physicalSize = const Size(951, 669);
      final landscapeMetrics = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: FoldableLayoutScope(
            metrics: landscapeMetrics,
            child: GfAdaptiveSplitView(
              master: Scaffold(
                appBar: GfAppBar(
                  title: const Text('列表'),
                  actions: <Widget>[
                    GfGlassIconButton.regular(
                      symbol: 'search',
                      tooltip: 'Search',
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
              detail: Scaffold(
                appBar: GfAppBar(
                  title: const Text('详情'),
                  actions: <Widget>[
                    GfGlassIconButton.regular(
                      symbol: 'ellipsis',
                      tooltip: 'DetailMore',
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(GfAppBar.radialHudClearanceKey), findsNothing);
    },
  );

  testWidgets('a full-width title stays in the leading half of a folded window', (
    tester,
  ) async {
    const size = Size(951, 669);
    const fold = Rect.fromLTRB(455.5, 0, 495.5, 669);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    for (final leading in [false, true]) {
      final safe = EdgeInsets.only(
        left: leading ? 84 : 0,
        right: leading ? 0 : 84,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: FoldableLayoutScope(
            metrics: FoldableLayoutMetrics.resolve(
              size: size,
              safeArea: safe,
              nativeWindow: GfNativeWindowSnapshot(
                size: size,
                safeArea: safe,
                divisionRects: const [fold],
              ),
            ),
            child: MediaQuery(
              data: MediaQueryData(
                size: size,
                padding: safe,
                viewPadding: safe,
              ),
              child: const Scaffold(
                appBar: GfAppBar(
                  leading: Icon(Icons.arrow_back),
                  title: Text(
                    'A long title for the expanded reader on a partially open display',
                    maxLines: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final title = tester.getRect(find.textContaining('expanded reader'));
      expect(title.left, greaterThanOrEqualTo(safe.left + 56));
      expect(title.right, lessThanOrEqualTo(fold.left));
    }
  });

  testWidgets('GfAppBar disables BackdropFilter under Tier C / clarity off', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.dark),
        home: const Scaffold(
          appBar: GfAppBar(
            title: Text('Tier C'),
            clarity: GfGlassClarity.off,
            tier: GfOpticalTier.tierC,
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
  });
}
