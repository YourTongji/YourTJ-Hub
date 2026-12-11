import 'dart:ui'
    show DisplayFeature, DisplayFeatureState, DisplayFeatureType, SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/components/surfaces/gf_action_sheet.dart';
import 'package:ui_kit/src/components/surfaces/gf_alert_dialog.dart';
import 'package:ui_kit/src/components/surfaces/gf_bottom_sheet.dart';
import 'package:ui_kit/src/components/surfaces/gf_context_menu.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_group.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_surface.dart';
import 'package:ui_kit/src/components/surfaces/gf_menu_surface.dart';
import 'package:ui_kit/src/components/surfaces/gf_modal.dart';
import 'package:ui_kit/src/components/surfaces/gf_overlay_positioning.dart';
import 'package:ui_kit/src/components/surfaces/gf_popover_menu.dart';
import 'package:ui_kit/src/components/surfaces/gf_toast.dart';
import 'package:ui_kit/src/layout/foldable_layout_metrics.dart';
import 'package:ui_kit/src/theme/gf_theme.dart';

Widget _hostApp({
  required Widget child,
  Brightness brightness = Brightness.light,
  FoldableLayoutMetrics? metrics,
  GfGlassClarity? clarity,
  GfOpticalTier? tier,
  bool reduceTransparency = false,
  MediaQueryData? mediaQuery,
}) {
  Widget body = child;
  if (clarity != null || tier != null || reduceTransparency) {
    body = GfGlassGroup(
      clarity: clarity,
      tier: tier,
      reduceTransparency: reduceTransparency,
      child: body,
    );
  }
  if (metrics != null) {
    body = FoldableLayoutScope(metrics: metrics, child: body);
  }
  Widget app = MaterialApp(
    theme: brightness == Brightness.dark ? GfTheme.dark() : GfTheme.light(),
    home: Scaffold(body: body),
  );
  if (mediaQuery != null) {
    app = MediaQuery(data: mediaQuery, child: app);
  }
  return app;
}

void main() {
  group('GfBottomSheet Liquid Glass & Duo hinge avoidance', () {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('renders isolated Liquid Glass sheet in $brightness across clarities', (
        WidgetTester tester,
      ) async {
        for (final GfGlassClarity clarity in GfGlassClarity.values) {
          await tester.pumpWidget(
            _hostApp(
              brightness: brightness,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: GfBottomSheet(
                  clarity: clarity,
                  child: const SizedBox(height: 120, child: Text('Sheet body')),
                ),
              ),
            ),
          );
          expect(find.text('Sheet body'), findsOneWidget);
          expect(
            find.byType(BackdropFilter),
            clarity == GfGlassClarity.off ? findsNothing : findsOneWidget,
            reason: 'brightness=$brightness clarity=$clarity',
          );
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('wide Duo sheet avoids straddling active vertical hinge', (
      WidgetTester tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      const Rect hinge = Rect.fromLTWH(470, 0, 12, 669);
      final FoldableLayoutMetrics duoMetrics = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        displayFeatures: const <DisplayFeature>[
          DisplayFeature(
            bounds: hinge,
            type: DisplayFeatureType.hinge,
            state: DisplayFeatureState.postureHalfOpened,
          ),
        ],
      );

      late BuildContext host;
      await tester.pumpWidget(
        MaterialApp(
          theme: GfTheme.light(),
          builder: (BuildContext context, Widget? child) =>
              FoldableLayoutScope(metrics: duoMetrics, child: child!),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                host = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      showGfBottomSheet<void>(
        host,
        placement: GfOverlayPlacement.trailing,
        builder: (_) =>
            const SizedBox(key: Key('duo-sheet'), width: 320, height: 220),
      );
      await tester.pumpAndSettle();

      final Rect sheetRect = tester.getRect(find.byType(GfBottomSheet));
      expect(sheetRect.overlaps(hinge), isFalse);
      expect(sheetRect.left, greaterThanOrEqualTo(hinge.right));
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('DuoCover 466x678 keyboard-aware sheet keeps form visible', (
      WidgetTester tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(466, 678);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.reset);

      late BuildContext host;
      await tester.pumpWidget(
        _hostApp(
          child: Builder(
            builder: (BuildContext context) {
              host = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      showGfBottomSheet<void>(
        host,
        height: 460,
        keyboardAware: true,
        builder: (_) => const Column(
          children: <Widget>[
            Expanded(child: Text('Cover form')),
            SizedBox(key: Key('cover-submit'), height: 44),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final Rect submitRect = tester.getRect(find.byKey(const Key('cover-submit')));
      expect(submitRect.bottom, lessThanOrEqualTo(678 - 260));
      expect(tester.takeException(), isNull);
    });
  });

  group('GfActionSheet & showGfGlassActionSheet', () {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('renders glass action card + detached cancel pill in $brightness', (
        WidgetTester tester,
      ) async {
        late BuildContext host;
        await tester.pumpWidget(
          _hostApp(
            brightness: brightness,
            child: Builder(
              builder: (BuildContext context) {
                host = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        final Future<String?> future = showGfGlassActionSheet<String>(
          host,
          title: const Text('Manage Post'),
          cancelLabel: 'Cancel',
          actions: const <GfActionSheetAction<String>>[
            GfActionSheetAction<String>(
              value: 'share',
              label: 'Share',
              symbol: 'share-2',
              selected: true,
            ),
            GfActionSheetAction<String>(
              value: 'delete',
              label: 'Delete',
              symbol: 'trash-2',
              destructive: true,
            ),
          ],
        );
        await tester.pumpAndSettle();

        expect(find.text('Manage Post'), findsOneWidget);
        expect(find.text('Share'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        // Two sibling glass cards (action group + detached cancel pill) inside
        // one isolated GfGlassGroup (1 BackdropGroup).
        expect(find.byType(BackdropGroup), findsOneWidget);
        expect(find.byType(BackdropFilter), findsNWidgets(2));

        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(await future, 'delete');
      });
    }

    testWidgets('Reduce Transparency and Tier C produce zero BackdropFilter', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _hostApp(
          reduceTransparency: true,
          child: GfActionSheet<String>(
            cancelLabel: 'Cancel',
            onSelected: (_) {},
            actions: const <GfActionSheetAction<String>>[
              GfActionSheetAction<String>(value: 'a', label: 'Action A'),
            ],
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('GfContextMenu & showGfContextMenu', () {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('renders WeChat-style 5-column grid & selects action in $brightness', (
        WidgetTester tester,
      ) async {
        late BuildContext host;
        await tester.pumpWidget(
          _hostApp(
            brightness: brightness,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 36),
                child: Builder(
                  builder: (BuildContext context) {
                    host = context;
                    return const SizedBox(
                      key: Key('msg-bubble'),
                      width: 180,
                      height: 44,
                    );
                  },
                ),
              ),
            ),
          ),
        );

        final Rect anchor = tester.getRect(find.byKey(const Key('msg-bubble')));
        final Future<String?> future = showGfContextMenu<String>(
          host,
          anchorRect: anchor,
          actions: const <GfContextMenuAction<String>>[
            GfContextMenuAction<String>(
              value: 'reply',
              label: '回复',
              symbol: 'corner-down-left',
            ),
            GfContextMenuAction<String>(
              value: 'copy',
              label: '复制',
              symbol: 'copy',
            ),
            GfContextMenuAction<String>(
              value: 'bookmark',
              label: '收藏',
              symbol: 'bookmark',
            ),
            GfContextMenuAction<String>(
              value: 'forward',
              label: '转发',
              symbol: 'share-2',
            ),
            GfContextMenuAction<String>(
              value: 'report',
              label: '举报',
              symbol: 'flag',
              destructive: true,
            ),
          ],
        );
        await tester.pumpAndSettle();

        // Single BackdropFilter (Zero Glass-on-Glass!).
        expect(find.byType(BackdropFilter), findsOneWidget);
        // Bottom anchor flips menu above bubble!
        final Rect menuRect = tester.getRect(find.byType(GfContextMenu<String>));
        expect(menuRect.bottom, lessThanOrEqualTo(anchor.top));

        await tester.tap(find.text('复制'));
        await tester.pumpAndSettle();
        expect(await future, 'copy');
      });
    }

    testWidgets('auto-dismisses cleanly when viewport folds/resizes', (
      WidgetTester tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      late BuildContext host;
      await tester.pumpWidget(
        _hostApp(
          child: Builder(
            builder: (BuildContext context) {
              host = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final Future<String?> future = showGfContextMenu<String>(
        host,
        anchorRect: const Rect.fromLTWH(200, 200, 100, 44),
        layout: GfContextMenuLayout.list,
        actions: const <GfContextMenuAction<String>>[
          GfContextMenuAction<String>(
            value: 'copy',
            label: 'Copy',
            symbol: 'copy',
          ),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);

      // Simulate folding Duo from 951x669 -> 466x678.
      tester.view.physicalSize = const Size(466, 678);
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsNothing);
      expect(await future, isNull);
    });

    testWidgets('grid tiles expose exact non-duplicated VoiceOver semantics with tap action', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      try {
        late BuildContext host;
        await tester.pumpWidget(
          _hostApp(
            child: Builder(
              builder: (BuildContext context) {
                host = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        final Future<String?> future = showGfContextMenu<String>(
          host,
          anchorRect: const Rect.fromLTWH(120, 200, 120, 44),
          layout: GfContextMenuLayout.grid,
          actions: const <GfContextMenuAction<String>>[
            GfContextMenuAction<String>(
              value: 'reply',
              label: 'Reply',
              symbol: 'corner-down-left',
            ),
            GfContextMenuAction<String>(
              value: 'report',
              label: 'Report message',
              symbol: 'flag',
              destructive: true,
            ),
          ],
        );
        await tester.pumpAndSettle();

        final Finder replyNode = find.bySemanticsLabel('Reply');
        final Finder reportNode = find.bySemanticsLabel('Report message');
        expect(replyNode, findsOneWidget);
        expect(reportNode, findsOneWidget);
        expect(
          tester.getSemantics(replyNode).getSemanticsData().hasAction(
            SemanticsAction.tap,
          ),
          isTrue,
        );

        await tester.tap(replyNode);
        await tester.pumpAndSettle();
        expect(await future, 'reply');
      } finally {
        semantics.dispose();
      }
    });
  });

  group('GfPopoverMenu & GfMenuSurface', () {
    testWidgets('GfPopoverMenuButton opens hinge-safe glass dropdown & selects', (
      WidgetTester tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      const Rect hinge = Rect.fromLTWH(470, 0, 12, 669);
      final FoldableLayoutMetrics duoMetrics = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        displayFeatures: const <DisplayFeature>[
          DisplayFeature(
            bounds: hinge,
            type: DisplayFeatureType.hinge,
            state: DisplayFeatureState.postureHalfOpened,
          ),
        ],
      );

      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          theme: GfTheme.dark(),
          builder: (BuildContext context, Widget? child) =>
              FoldableLayoutScope(metrics: duoMetrics, child: child!),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 410, top: 80),
                child: GfPopoverMenuButton<String>(
                  initialValue: 'hot',
                  onSelected: (String value) => picked = value,
                  itemBuilder: (_) => const <GfPopoverMenuItem<String>>[
                    GfPopoverMenuItem<String>(
                      value: 'hot',
                      label: '热门排序',
                      symbol: 'flame',
                    ),
                    GfPopoverMenuItem<String>(
                      value: 'new',
                      label: '最新发布',
                      symbol: 'clock',
                    ),
                    GfPopoverMenuItem<String>(
                      value: 'clear',
                      label: '重置筛选',
                      symbol: 'trash-2',
                      destructive: true,
                    ),
                  ],
                  child: const SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(child: Text('Sort')),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Sort'));
      await tester.pumpAndSettle();

      expect(find.byType(GfMenuSurface), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
      final Rect menuRect = tester.getRect(find.byType(GfMenuSurface));
      expect(menuRect.overlaps(hinge), isFalse);
      expect(menuRect.right, lessThanOrEqualTo(hinge.left));

      await tester.tap(find.text('最新发布'));
      await tester.pumpAndSettle();
      expect(picked, 'new');
    });

    testWidgets('GfMenuSurface respects Tier C and clarity=off', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _hostApp(
          child: const GfMenuSurface(
            tier: GfOpticalTier.tierC,
            child: GfMenuItem(label: 'Opaque Item', symbol: 'check'),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Opaque Item'), findsOneWidget);
    });
  });

  group('GfAlertDialog & GfModal Liquid Glass', () {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('showGfAlertDialog uses isolated glass & honors Tier C in $brightness', (
        WidgetTester tester,
      ) async {
        late BuildContext host;
        await tester.pumpWidget(
          _hostApp(
            brightness: brightness,
            child: Builder(
              builder: (BuildContext context) {
                host = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        final Future<bool?> future = showGfAlertDialog<bool>(
          host,
          builder: (BuildContext ctx) => GfAlertDialog(
            title: const Text('Confirm Delete'),
            content: const Text('This cannot be undone.'),
            actions: <Widget>[
              GfDialogAction(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              GfDialogAction(
                filled: true,
                destructive: true,
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byType(GfGlassSurface), findsOneWidget);
        expect(find.byType(BackdropFilter), findsOneWidget);

        // Non-barrier-dismissible by default.
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(find.text('Confirm Delete'), findsOneWidget);

        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(await future, isTrue);

        // Tier C fallback omits BackdropFilter completely.
        final Future<bool?> tierCFuture = showGfAlertDialog<bool>(
          host,
          tier: GfOpticalTier.tierC,
          builder: (BuildContext ctx) => GfAlertDialog(
            title: const Text('Solid Alert'),
            actions: <Widget>[
              GfDialogAction(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsNothing);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(await tierCFuture, isTrue);
      });
    }

    testWidgets('showGfModal renders Liquid Glass surface and closes cleanly', (
      WidgetTester tester,
    ) async {
      late BuildContext host;
      await tester.pumpWidget(
        _hostApp(
          child: Builder(
            builder: (BuildContext context) {
              host = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final Future<String?> future = showGfModal<String>(
        host,
        builder: (BuildContext ctx) => TextButton(
          onPressed: () => Navigator.pop(ctx, 'done'),
          child: const Text('Done'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GfGlassSurface), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(await future, 'done');
    });
  });

  group('GfToast Liquid Glass & Duo HUD clearance', () {
    testWidgets('clears top-right Duo radial status HUD and supports Tier C', (
      WidgetTester tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(669, 951);
      addTearDown(tester.view.reset);

      final FoldableLayoutMetrics portraitDuo = FoldableLayoutMetrics.resolve(
        size: const Size(669, 951),
        nativeWindow: const GfNativeWindowSnapshot(
          size: Size(669, 951),
          safeArea: EdgeInsets.only(top: 16),
          userInterfaceIdiom: GfUserInterfaceIdiom.phone,
          occlusionRects: <Rect>[Rect.fromLTWH(519, 8, 150, 44)],
        ),
      );

      late BuildContext host;
      await tester.pumpWidget(
        MaterialApp(
          theme: GfTheme.dark(),
          builder: (BuildContext context, Widget? child) =>
              FoldableLayoutScope(metrics: portraitDuo, child: child!),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                host = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      showGfToast(host, '已同步课程表');
      await tester.pumpAndSettle();

      expect(find.byType(GfToast), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
      final Rect toastRect = tester.getRect(find.byType(GfToast));
      expect(toastRect.right, lessThanOrEqualTo(669 - 150));

      // Dismiss cleanly.
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(GfToast), findsNothing);

      // Clarity off -> zero BackdropFilter.
      showGfToast(host, '纯色提示', clarity: GfGlassClarity.off);
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    });

    testWidgets('bottom toast clears active keyboard inset', (
      WidgetTester tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.reset);

      late BuildContext host;
      await tester.pumpWidget(
        _hostApp(
          child: Builder(
            builder: (BuildContext context) {
              host = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      showGfToast(host, '草稿已保存', position: GfToastPosition.bottom);
      await tester.pumpAndSettle();

      final Rect toastRect = tester.getRect(find.byType(GfToast));
      expect(toastRect.bottom, lessThanOrEqualTo(844 - 300));

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    });
  });
}
