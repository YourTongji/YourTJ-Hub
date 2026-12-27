import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ui_kit/ui_kit.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/settings/profile_image_editor.dart';
import 'package:forum_app/src/widgets/profile_image_crop.dart';

import 'fixtures/folded_duo.dart';

ProfileCropSource stripes() {
  final image = img.Image(width: 30, height: 10);
  for (final pixel in image) {
    pixel.setRgb(
      pixel.x < 10 ? 255 : 0,
      pixel.x >= 10 && pixel.x < 20 ? 255 : 0,
      pixel.x >= 20 ? 255 : 0,
    );
  }
  return prepareProfileCrop(img.encodePng(image));
}

void main() {
  test(
    'dragged selection exports the visible pixels and clamps at image edges',
    () {
      final source = stripes();
      final centered = ProfileCropGeometry(
        source: const Size(30, 10),
        viewport: const Size(100, 100),
        zoom: 1,
        offset: Offset.zero,
      );
      final moved = ProfileCropGeometry(
        source: const Size(30, 10),
        viewport: const Size(100, 100),
        zoom: 1,
        offset: const Offset(-999, 999),
      );
      expect(centered.selection, const Rect.fromLTWH(10, 0, 10, 10));
      expect(moved.selection, const Rect.fromLTWH(20, 0, 10, 10));
      final avatar = img.decodeWebP(
        exportProfileCrop(
          ProfileCropExport(source, moved.selection, cover: false),
        ),
      )!;
      expect((avatar.width, avatar.height), (300, 300));
      final pixel = avatar.getPixel(150, 150);
      expect([pixel.r, pixel.g, pixel.b], [0, 0, 255]);
      final cover = img.decodeWebP(
        exportProfileCrop(
          ProfileCropExport(source, centered.selection, cover: true),
        ),
      )!;
      expect((cover.width, cover.height), (1600, 320));
    },
  );

  test('camera orientation is normalized before crop coordinates are used', () {
    final image = img.Image(width: 30, height: 10);
    image.exif.imageIfd.orientation = 6;
    final source = prepareProfileCrop(img.encodeJpg(image));
    expect((source.width, source.height), (10, 30));
    expect(
      () => prepareProfileCrop(Uint8List.fromList([1, 2, 3])),
      throwsFormatException,
    );
  });

  test('cover preview rejects a viewport outside the exported image', () {
    expect(
      () => ProfileImageEditor(
        source: stripes(),
        cover: true,
        coverPreviewAspectRatio: 0,
        onSave: (_) async {},
      ),
      throwsAssertionError,
    );
    expect(
      () => ProfileImageEditor(
        source: stripes(),
        cover: true,
        coverPreviewAspectRatio: 6,
        onSave: (_) async {},
      ),
      throwsAssertionError,
    );
  });

  for (final cover in [false, true]) {
    testWidgets('tabletop separates the crop and tools (cover=$cover)', (
      tester,
    ) async {
      const size = duoInnerPortraitSize;
      const fold = duoPortraitDivision;
      const safe = EdgeInsets.only(top: 82, bottom: 34);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size
        ..viewPadding = const FakeViewPadding(top: 82, bottom: 34)
        ..padding = const FakeViewPadding(top: 82, bottom: 34);
      addTearDown(tester.view.reset);
      final folded = ValueNotifier<bool>(true);
      addTearDown(folded.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => ValueListenableBuilder<bool>(
            valueListenable: folded,
            builder: (context, active, _) => FoldableLayoutScope(
              metrics: FoldableLayoutMetrics.fromContext(
                context,
                nativeWindow: GfNativeWindowSnapshot(
                  size: size,
                  safeArea: safe,
                  divisionRects: [if (active) fold],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.only(top: 44),
                child: child,
              ),
            ),
          ),
          home: ProfileImageEditor(
            source: stripes(),
            cover: cover,
            onSave: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final preview = find.byKey(const Key('profile-image-crop'));
      final slider = find.byType(Slider);
      final reset = find.text('Reset position');
      final crop = tester.getRect(preview);
      expect(crop.width / crop.height, closeTo(cover ? 5 : 1, .01));
      expect(crop.width, greaterThan(cover ? 400 : 150));
      expect(crop.bottom, lessThanOrEqualTo(fold.top));
      expect(tester.getRect(slider).top, greaterThanOrEqualTo(fold.bottom));
      expect(
        tester.getRect(reset).bottom,
        lessThanOrEqualTo(size.height - safe.bottom),
      );
      await tester.tap(slider);
      await tester.pumpAndSettle();
      final value = tester.widget<Slider>(slider).value;
      expect(value, greaterThan(1));
      for (final active in [false, true]) {
        folded.value = active;
        await tester.pumpAndSettle();
        expect(tester.widget<Slider>(slider).value, value);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider).value, 1);
    });

    testWidgets(
      'short landscape shows the whole crop and controls cover=$cover',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = duoCoverLandscapeNoticeSize;
        tester.view.viewPadding = const FakeViewPadding(right: 84, bottom: 34);
        tester.view.padding = const FakeViewPadding(right: 84, bottom: 34);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ProfileImageEditor(
              source: stripes(),
              cover: cover,
              onSave: (_) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final frame = find.byKey(const Key('profile-image-crop'));
        final crop = tester.getRect(frame);
        expect(crop.width / crop.height, closeTo(cover ? 5 : 1, .01));
        expect(crop.width, greaterThan(cover ? 400 : 150));
        expect(crop.bottom, lessThanOrEqualTo(388));
        expect(crop.right, lessThanOrEqualTo(594));
        expect(find.byType(Slider).hitTestable(), findsOneWidget);
        expect(find.text('Reset position').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('an empty crop pane does not mutate the zoom selection', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = duoCoverHudNoticeSize;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ProfileImageEditor(
          source: stripes(),
          cover: false,
          onSave: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final zoom = tester.widget<Slider>(find.byType(Slider)).onChanged!;
    zoom(2);
    await tester.pumpAndSettle();
    tester.view.padding = const FakeViewPadding(left: 180, right: 180);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-image-crop')), findsNothing);
    expect(find.byType(Slider), findsNothing);
    expect(tester.takeException(), isNull);
    tester.view.padding = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('folding keeps the same source region after a pan', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = duoCoverHudNoticeSize;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ProfileImageEditor(
          source: stripes(),
          cover: false,
          onSave: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final frame = find.byKey(const Key('profile-image-crop'));
    final image = find.descendant(of: frame, matching: find.byType(Image));
    double selectedCenter() {
      final source = tester.getRect(image);
      return (tester.getCenter(frame).dx - source.left) / source.width;
    }

    await tester.tap(find.byType(Slider));
    await tester.pumpAndSettle();
    final scale = tester.getSize(frame).width / tester.getSize(image).width;
    expect(scale, lessThan(.25));
    await tester.timedDrag(
      frame,
      const Offset(-90, 0),
      const Duration(milliseconds: 400),
    );
    await tester.pumpAndSettle();
    final initial = selectedCenter();
    expect(initial, greaterThan(.51));
    for (final size in [
      duoLandscapeHudNoticeSize,
      duoCoverLandscapeHudNoticeSize,
      duoCoverHudNoticeSize,
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(selectedCenter(), closeTo(initial, .001));
      expect(
        tester.getSize(frame).width / tester.getSize(image).width,
        closeTo(scale, .001),
      );
    }
    expect(tester.takeException(), isNull);
  });

  for (final ratio in [2.25, 3.0, 3.8]) {
    testWidgets(
      'cover safe area matches profile ratio $ratio on a narrow phone',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ProfileImageEditor(
              source: stripes(),
              cover: true,
              coverPreviewAspectRatio: ratio,
              confirmLabel: 'Use photo',
              onSave: (_) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final full = tester.getRect(
          find.byKey(const Key('profile-image-crop')),
        );
        final visible = tester.getRect(
          find.byKey(const Key('profile-cover-visible-region')),
        );
        expect(full.width / full.height, closeTo(5, .01));
        expect(visible.width, closeTo(full.width * ratio / 5, .01));
        expect(visible.center.dx, closeTo(full.center.dx, .01));
        expect(find.text('Use photo'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'failed upload retains the crop and successful retry closes the editor',
    (tester) async {
      final attempts = <Uint8List>[];
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          theme: gfThemeData(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: Text('Profile')),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => ProfileImageEditor(
            source: stripes(),
            cover: false,
            onSave: (bytes) async {
              attempts.add(bytes);
              if (attempts.length == 1) throw StateError('offline');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Reveal the blue stripe at the right edge. The crop remains blue on retry.
      await tester.timedDrag(
        find.byKey(const Key('profile-image-crop')),
        const Offset(-1000, 0),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      Future<void> saveAndWait(int count) async {
        await tester.runAsync(() async {
          await tester.tap(find.text('Save'));
          final deadline = DateTime.now().add(const Duration(seconds: 10));
          while (attempts.length < count && DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
        await tester.pumpAndSettle();
        expect(attempts.length, count);
      }

      await saveAndWait(1);
      expect(find.byType(ProfileImageEditor), findsOneWidget);
      expect(find.text('Reset position'), findsOneWidget);
      await saveAndWait(2);
      expect(attempts.last, attempts.first);
      final avatar = img.decodeWebP(attempts.last)!;
      expect(avatar.getPixel(150, 150).b, 255);
      expect(find.byType(ProfileImageEditor), findsNothing);
      expect(find.text('Profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
