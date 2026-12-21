import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/app_config.dart';
import 'package:forum_app/src/updates/preview_status.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/folded_duo.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1000000);
  const sha = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  Map<String, dynamic> status() => {
    'schema': 1,
    'updatedAt': 999,
    'active': {
      'source': sha,
      'phase': 'testing',
      'until': 2000,
      'artifacts': {
        'dev': ['web', 'android'],
      },
    },
  };
  PreviewValidity classify(Object? data) => previewValidity(
    data,
    source: sha,
    purpose: 'dev',
    artifact: 'android',
    now: now,
  );

  test(
    'preview status uses the current artifact rather than Android readiness',
    () {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        final artifact = previewArtifact;
        expect(
          artifact,
          platform.name == 'iOS'
              ? 'ios'
              : platform.name == 'ohos'
              ? 'harmonyos'
              : platform.name,
        );
        final ready = previewValidity(
          {
            'schema': 2,
            'updatedAt': 999,
            'source': sha,
            'platforms': {
              'android': {'source': sha},
            },
          },
          source: sha,
          purpose: 'dev',
          artifact: artifact,
          now: now,
        );
        expect(
          ready,
          platform == TargetPlatform.android
              ? PreviewValidity.current
              : PreviewValidity.unknown,
        );
      }
    },
  );

  test(
    'continuous dev builds do not expire while their source stays current',
    () {
      expect(
        classify({
          'schema': 2,
          'updatedAt': 1,
          'source': sha,
          'platforms': {
            'android': {'source': sha},
          },
        }),
        PreviewValidity.current,
      );
    },
  );

  test(
    'fixed SHA remains valid across rebuilds; superseded/ended previews are stale',
    () {
      expect(classify(status()), PreviewValidity.current);
      final changed = status();
      (changed['active'] as Map)['source'] = 'b' * 40;
      expect(classify(changed), PreviewValidity.stale);
      changed['active'] = null;
      expect(classify(changed), PreviewValidity.stale);
      for (final phase in [
        'paused',
        'waiting',
        'aborted',
        'closed',
        'cancelled',
      ]) {
        final ended = status();
        (ended['active'] as Map)['phase'] = phase;
        expect(classify(ended), PreviewValidity.stale);
      }
      final expired = status();
      (expired['active'] as Map)['until'] = 900;
      expect(classify(expired), PreviewValidity.stale);
    },
  );

  test('missing, malformed, old and future status never claims current', () {
    for (final data in [
      null,
      {},
      {'schema': 1},
      status()..['updatedAt'] = -100000,
      status()..['updatedAt'] = 999999,
    ]) {
      expect(classify(data), PreviewValidity.unknown);
    }
  });

  testWidgets('expanded build details follow a fold without moving the app', (
    tester,
  ) async {
    const size = duoLandscapeSize;
    const fold = duoDivision;
    const content = Key('preview-content');
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    Future<void> pump(EdgeInsets safe, List<Rect> divisions) async {
      final padding = FakeViewPadding(left: safe.left, right: safe.right);
      tester.view.padding = tester.view.viewPadding = padding;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FoldableLayoutScope(
            metrics: FoldableLayoutMetrics.resolve(
              size: size,
              safeArea: safe,
              nativeWindow: GfNativeWindowSnapshot(
                size: size,
                safeArea: safe,
                divisionRects: divisions,
              ),
            ),
            child: PreviewStatusHost(
              fetchStatus: () async => null,
              child: const SizedBox.expand(key: content),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final toggle = find.byKey(const Key('preview-status-toggle'));
    final notice = find.textContaining('Cannot read');
    final builds = find.text('Dev builds');
    const right = EdgeInsets.only(right: 84);
    await pump(right, [fold]);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    for (final item in [toggle, notice, builds]) {
      expect(tester.getRect(item).right, lessThanOrEqualTo(fold.left));
    }
    expect(tester.getSize(find.byKey(content)).width, size.width);
    await tester.ensureVisible(builds);
    await tester.pumpAndSettle();
    expect(builds.hitTestable(), findsOneWidget);

    await pump(const EdgeInsets.only(left: 84), [fold]);
    for (final item in [toggle, notice, builds]) {
      expect(tester.getRect(item).left, greaterThanOrEqualTo(fold.right));
    }
    await pump(right, []);
    expect(tester.getRect(toggle).width, size.width - right.horizontal);
    expect(notice, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a moving overlay cannot paint across the dev label', (
    tester,
  ) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RepaintBoundary(
          key: boundary,
          child: PreviewStatusHost(
            fetchStatus: () async => null,
            child: Transform.translate(
              offset: const Offset(0, -24),
              child: const ColoredBox(
                color: Color(0xffff0000),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final top = tester
        .getBottomLeft(find.byKey(const Key('preview-status-toggle')))
        .dy;
    await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final pixel = (top.round() - 2) * image.width + 2;
      expect(rgba!.getUint8(pixel * 4 + 1), isNonZero);
      image.dispose();
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a tall landscape keyboard can use the status row without remounting the app',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(874, 402)
        ..padding = const FakeViewPadding(left: 62, right: 62, bottom: 20)
        ..viewPadding = const FakeViewPadding(left: 62, right: 62, bottom: 20);
      addTearDown(tester.view.reset);
      const key = ValueKey('workspace');
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) =>
              PreviewStatusHost(fetchStatus: () async => null, child: child!),
          home: const Scaffold(
            key: key,
            body: SafeArea(child: TextField()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byType(EditableText);
      final before = tester.state<EditableTextState>(field);
      await tester.enterText(field, 'work in progress');
      final label = find.byKey(const Key('preview-status-toggle'));
      for (final inset in [180.0, 224.0, 343.0, 0.0]) {
        tester.view
          ..padding = FakeViewPadding(
            left: 62,
            right: 62,
            bottom: inset == 0 ? 20 : 0,
          )
          ..viewInsets = FakeViewPadding(bottom: inset);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final hide = inset == 224 || inset == 343;
        expect(label, hide ? findsNothing : findsOneWidget);
        expect(tester.getTopLeft(find.byKey(key)).dy, hide ? 0 : 44);
        expect(tester.state<EditableTextState>(field), same(before));
        expect(before.widget.controller.text, 'work in progress');
        expect(before.widget.focusNode.hasFocus, isTrue);
        expect(field.hitTestable(), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('preview status leaves one row and expands for the full notice', (
    tester,
  ) async {
    const viewport = Key('forum');
    var pageTaps = 0;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (size, right, scale) in [
      (duoCoverSize, 84.0, 1.0),
      (const Size(320, 568), 0.0, 2.0),
      (duoLandscapeSize, 84.0, 1.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.padding = tester.view.viewPadding = FakeViewPadding(
        right: right,
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: child!,
          ),
          home: PreviewStatusHost(
            fetchStatus: () async => throw Exception('offline'),
            child: GestureDetector(
              key: viewport,
              behavior: HitTestBehavior.opaque,
              onTap: () => pageTaps++,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(find.byKey(viewport)).dy;
      expect(top, inInclusiveRange(44, 56));
      final label = find.text(
        scale > 1
            ? (AppConfig.isDev ? 'DEV' : 'PROD TEST')
            : AppConfig.previewLabel,
      );
      final toggle = find.byKey(const Key('preview-status-toggle'));
      expect(label, findsOneWidget);
      expect(find.text('Status unknown'), findsOneWidget);
      expect(find.textContaining('Cannot read'), findsNothing);
      expect(
        tester.getTopRight(label).dx,
        lessThanOrEqualTo(size.width - right),
      );
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text(AppConfig.previewLabel), findsOneWidget);
      expect(find.text('Dev builds'), findsOneWidget);
      expect(find.textContaining('Cannot read'), findsOneWidget);
      final before = pageTaps;
      await tester.tap(find.byKey(viewport));
      expect(pageTaps, before + 1);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(viewport)).dy, top);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  test(
    'a newer source building is different from an available newer package',
    () {
      final data = {
        'schema': 2,
        'updatedAt': 999,
        'source': 'b' * 40,
        'platforms': {
          'android': {'source': sha},
        },
      };
      expect(classify(data), PreviewValidity.building);
      data['platforms'] = {
        'android': {'source': 'b' * 40},
      };
      expect(classify(data), PreviewValidity.stale);
      data['platforms'] = {};
      expect(classify(data), PreviewValidity.unknown);
    },
  );
}
