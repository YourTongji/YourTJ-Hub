import 'dart:ui'
    show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/layout/foldable_layout_metrics.dart';

import '../helpers.dart';

void main() {
  group('FoldableLayoutMetrics.resolveWindowClass', () {
    test('classifies CompactSlab narrow and tall phones', () {
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(320, 568)),
        GfWindowClass.compactSlab,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(375, 667)),
        GfWindowClass.compactSlab,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(390, 844)),
        GfWindowClass.compactSlab,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(429, 700)),
        GfWindowClass.compactSlab,
      );
      // Tall wide slab phone (iPhone 17 Pro Max 440x956) stays CompactSlab.
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(440, 956)),
        GfWindowClass.compactSlab,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(579, 760)),
        GfWindowClass.compactSlab,
      );
    });

    test('classifies DuoCover passport cover and 50/50 split half', () {
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(430, 759)),
        GfWindowClass.duoCover,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(466, 678)),
        GfWindowClass.duoCover,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(470, 669)),
        GfWindowClass.duoCover,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(579, 759)),
        GfWindowClass.duoCover,
      );
    });

    test('classifies DuoInnerPortrait unfolded portrait and medium portrait', () {
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(580, 900)),
        GfWindowClass.duoInnerPortrait,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(669, 951)),
        GfWindowClass.duoInnerPortrait,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(768, 1024)),
        GfWindowClass.duoInnerPortrait,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(819, 1024)),
        GfWindowClass.duoInnerPortrait,
      );
    });

    test('classifies DuoInnerLandscape and LargeTablet with 1.4 textScale gate', () {
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(820, 669)),
        GfWindowClass.duoInnerLandscape,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(951, 669)),
        GfWindowClass.duoInnerLandscape,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(const Size(1099, 744)),
        GfWindowClass.duoInnerLandscape,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(
          const Size(1100, 744),
          textScale: 1.0,
        ),
        GfWindowClass.largeTablet,
      );
      expect(
        FoldableLayoutMetrics.resolveWindowClass(
          const Size(1100, 744),
          textScale: 1.4,
        ),
        GfWindowClass.largeTablet,
      );
      // textScale > 1.4 downgrades largeTablet back to duoInnerLandscape.
      expect(
        FoldableLayoutMetrics.resolveWindowClass(
          const Size(1366, 1024),
          textScale: 1.45,
        ),
        GfWindowClass.duoInnerLandscape,
      );
    });
  });

  group('FoldableLayoutMetrics capabilities & geometry', () {
    test('projects a live window division only into matching split bounds', () {
      const vertical = Rect.fromLTRB(455.5, 0, 495.5, 669);
      const horizontal = Rect.fromLTRB(0, 315, 951, 355);
      Rect? division(double width, {Rect fold = vertical}) =>
          FoldableLayoutMetrics.resolve(
            size: Size(width, 420),
            nativeWindow: GfNativeWindowSnapshot(
              size: const Size(951, 669),
              safeArea: const EdgeInsets.only(left: 84),
              divisionRects: [fold],
            ),
          ).verticalDivisionForWidth(width, minLeading: 300, minTrailing: 300);

      expect(division(951), vertical);
      expect(division(867), vertical.translate(-84, 0));
      expect(division(669), isNull); // Stale landscape frame after rotation.
      expect(division(380), isNull); // Nested reader.
      expect(division(951, fold: horizontal), isNull);
      expect(division(951, fold: vertical.translate(200, 0)), isNull);
      expect(division(867, fold: vertical.translate(-100, 0)), isNull);
    });

    test('exposes split view, side thumb rail, and sidebar flags accurately', () {
      final compact = FoldableLayoutMetrics.resolve(size: const Size(390, 844));
      expect(compact.supportsSplitView, isFalse);
      expect(compact.usesSideThumbRail, isFalse);
      expect(compact.railWidth, 0.0);
      expect(compact.usesExtendedSidebar, isFalse);

      final cover = FoldableLayoutMetrics.resolve(size: const Size(466, 678));
      expect(cover.supportsSplitView, isFalse);
      expect(cover.usesSideThumbRail, isFalse);
      expect(cover.railWidth, 0.0);

      final portrait = FoldableLayoutMetrics.resolve(size: const Size(669, 951));
      expect(portrait.supportsSplitView, isFalse);
      expect(portrait.usesSideThumbRail, isFalse);
      expect(portrait.railWidth, 0.0);

      final landscape = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
      );
      expect(landscape.supportsSplitView, isTrue);
      expect(landscape.usesSideThumbRail, isTrue);
      expect(landscape.railWidth, 88.0);
      expect(landscape.usesExtendedSidebar, isFalse);

      final tablet = FoldableLayoutMetrics.resolve(size: const Size(1280, 900));
      expect(tablet.supportsSplitView, isTrue);
      expect(tablet.usesSideThumbRail, isFalse);
      expect(tablet.railWidth, 0.0);
      expect(tablet.usesExtendedSidebar, isTrue);
      expect(tablet.extendedSidebarWidth, 220.0);
    });

    test('railEdge priority is userOverride > native verticalBarEdge > trailing', () {
      const nativeLeading = GfNativeWindowSnapshot(
        size: Size(951, 669),
        safeArea: EdgeInsets.only(left: 84),
        verticalBarEdge: GfVerticalBarEdge.leading,
      );

      final defaultMetrics = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
      );
      expect(defaultMetrics.railEdge, GfVerticalBarEdge.trailing);

      final nativeMetrics = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        nativeWindow: nativeLeading,
      );
      expect(nativeMetrics.railEdge, GfVerticalBarEdge.leading);

      final userOverrideMetrics = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        nativeWindow: nativeLeading,
        userRailEdgeOverride: GfVerticalBarEdge.trailing,
      );
      expect(userOverrideMetrics.railEdge, GfVerticalBarEdge.trailing);
    });

    test('merges native divisionRects and Flutter displayFeatures into hingeRect', () {
      const nativeHinge = Rect.fromLTWH(470, 0, 12, 669);
      const nativeSnapshot = GfNativeWindowSnapshot(
        size: Size(951, 669),
        safeArea: EdgeInsets.zero,
        divisionRects: <Rect>[nativeHinge],
      );

      final fromNative = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        nativeWindow: nativeSnapshot,
      );
      expect(fromNative.divisionRects, const <Rect>[nativeHinge]);
      expect(fromNative.hingeRect, nativeHinge);
      expect(fromNative.hasVerticalHinge, isTrue);
      expect(fromNative.hasHorizontalHinge, isFalse);

      const androidFold = DisplayFeature(
        bounds: Rect.fromLTWH(0, 330, 951, 10),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      );
      const cutout = DisplayFeature(
        bounds: Rect.fromLTWH(400, 0, 120, 32),
        type: DisplayFeatureType.cutout,
        state: DisplayFeatureState.unknown,
      );

      final fromFlutter = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        displayFeatures: const <DisplayFeature>[cutout, androidFold],
      );
      expect(fromFlutter.divisionRects, const <Rect>[
        Rect.fromLTWH(0, 330, 951, 10),
      ]);
      expect(fromFlutter.hingeRect, const Rect.fromLTWH(0, 330, 951, 10));
      expect(fromFlutter.hasHorizontalHinge, isTrue);
      expect(fromFlutter.hasVerticalHinge, isFalse);

      // Deduplicates near-identical native + Flutter hinge rects.
      const matchingFlutterHinge = DisplayFeature(
        bounds: Rect.fromLTWH(470, 0, 12, 669),
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureFlat,
      );
      final deduplicated = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        nativeWindow: nativeSnapshot,
        displayFeatures: const <DisplayFeature>[matchingFlutterHinge],
      );
      expect(deduplicated.divisionRects.length, 1);
      expect(deduplicated.hingeRect, nativeHinge);
    });

    test('computes radialHudTopRightInset from occlusions and posture', () {
      const portraitHud = GfNativeWindowSnapshot(
        size: Size(669, 951),
        safeArea: EdgeInsets.only(top: 24, bottom: 20),
        occlusionRects: <Rect>[Rect.fromLTWH(519, 0, 150, 44)],
        userInterfaceIdiom: GfUserInterfaceIdiom.phone,
      );
      final portrait = FoldableLayoutMetrics.resolve(
        size: const Size(669, 951),
        safeArea: portraitHud.safeArea,
        nativeWindow: portraitHud,
      );
      expect(portrait.radialHudTopRightInset, 150.0);

      // iPad portrait without top-right occlusion keeps 0 right inset.
      const ipadPortrait = GfNativeWindowSnapshot(
        size: Size(768, 1024),
        safeArea: EdgeInsets.only(top: 24, bottom: 20),
        userInterfaceIdiom: GfUserInterfaceIdiom.pad,
      );
      final ipad = FoldableLayoutMetrics.resolve(
        size: const Size(768, 1024),
        safeArea: ipadPortrait.safeArea,
        nativeWindow: ipadPortrait,
      );
      expect(ipad.radialHudTopRightInset, 0.0);

      // Duo landscape trailing rail reserves at least 88dp on top-right.
      final landscape = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
      );
      expect(landscape.radialHudTopRightInset, 88.0);
    });

    test('isLandscapeKeyboardCrunch triggers only on DuoInnerLandscape > 120', () {
      final landscape = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
      );
      expect(landscape.isLandscapeKeyboardCrunchForInset(0), isFalse);
      expect(landscape.isLandscapeKeyboardCrunchForInset(120), isFalse);
      expect(landscape.isLandscapeKeyboardCrunchForInset(121), isTrue);
      expect(landscape.isLandscapeKeyboardCrunchForInset(310), isTrue);

      final portrait = FoldableLayoutMetrics.resolve(size: const Size(669, 951));
      expect(portrait.isLandscapeKeyboardCrunchForInset(310), isFalse);

      final tablet = FoldableLayoutMetrics.resolve(size: const Size(1280, 900));
      expect(tablet.isLandscapeKeyboardCrunchForInset(310), isFalse);
    });
  });

  group('Optical tier, clarity & accessibility degradation', () {
    test('iOS 27 runs Tier A; iOS 15-18 runs Tier B', () {
      final ios27 = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        platform: TargetPlatform.iOS,
        shaderSupported: true,
        opticalEnvironment: const GfOpticalEnvironment(iosMajorVersion: 27),
      );
      expect(ios27.opticalTier, GfOpticalTier.tierA);
      expect(ios27.usesOpticalBlur, isTrue);
      expect(ios27.usesFluidMotion, isTrue);
      expect(ios27.clarity, GfGlassClarity.balanced);

      final ios18 = FoldableLayoutMetrics.resolve(
        size: const Size(390, 844),
        platform: TargetPlatform.iOS,
        shaderSupported: true,
        opticalEnvironment: const GfOpticalEnvironment(iosMajorVersion: 18),
      );
      expect(ios18.opticalTier, GfOpticalTier.tierB);
      expect(ios18.usesOpticalBlur, isTrue);
    });

    test('reduceMotion disables fluidMotion without disabling optical blur', () {
      final metrics = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        platform: TargetPlatform.iOS,
        shaderSupported: true,
        disableAnimations: true,
        opticalEnvironment: const GfOpticalEnvironment(
          iosMajorVersion: 27,
          reduceMotion: true,
        ),
      );
      expect(metrics.usesFluidMotion, isFalse);
      expect(metrics.usesOpticalBlur, isTrue);
      expect(metrics.opticalTier, GfOpticalTier.tierA);
    });

    test('reduceTransparency, increaseContrast, lowPower, and serious thermal force Tier C', () {
      for (final env in const <GfOpticalEnvironment>[
        GfOpticalEnvironment(iosMajorVersion: 27, reduceTransparency: true),
        GfOpticalEnvironment(iosMajorVersion: 27, increaseContrast: true),
        GfOpticalEnvironment(iosMajorVersion: 27, lowPowerMode: true),
        GfOpticalEnvironment(
          iosMajorVersion: 27,
          thermalState: GfThermalState.serious,
        ),
        GfOpticalEnvironment(
          iosMajorVersion: 27,
          thermalState: GfThermalState.critical,
        ),
      ]) {
        final metrics = FoldableLayoutMetrics.resolve(
          size: const Size(951, 669),
          platform: TargetPlatform.iOS,
          shaderSupported: true,
          opticalEnvironment: env,
        );
        expect(metrics.opticalTier, GfOpticalTier.tierC, reason: '$env');
        expect(metrics.usesOpticalBlur, isFalse, reason: '$env');
      }
    });

    test('fair thermal and frosted clarity cap at Tier B; HarmonyOS uses Tier C', () {
      final fairThermal = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        platform: TargetPlatform.iOS,
        shaderSupported: true,
        opticalEnvironment: const GfOpticalEnvironment(
          iosMajorVersion: 27,
          thermalState: GfThermalState.fair,
        ),
      );
      expect(fairThermal.opticalTier, GfOpticalTier.tierB);
      expect(fairThermal.usesOpticalBlur, isTrue);

      final frosted = FoldableLayoutMetrics.resolve(
        size: const Size(951, 669),
        platform: TargetPlatform.iOS,
        shaderSupported: true,
        userClarity: GfGlassClarity.frosted,
        opticalEnvironment: const GfOpticalEnvironment(iosMajorVersion: 27),
      );
      expect(frosted.opticalTier, GfOpticalTier.tierB);
      expect(frosted.clarity, GfGlassClarity.frosted);

      final harmony = FoldableLayoutMetrics.resolve(
        size: const Size(840, 720),
        platform: TargetPlatform.android,
        isHarmonyOs: true,
        shaderSupported: true,
      );
      expect(harmony.opticalTier, GfOpticalTier.tierC);
      expect(harmony.usesOpticalBlur, isFalse);

      // Android large foldable > 900,000 dp^2 caps at Tier B.
      final largeAndroidFold = FoldableLayoutMetrics.resolve(
        size: const Size(1000, 950),
        platform: TargetPlatform.android,
        shaderSupported: true,
        opticalEnvironment: const GfOpticalEnvironment(androidSdkInt: 35),
      );
      expect(largeAndroidFold.opticalTier, GfOpticalTier.tierB);
    });
  });

  group('Native message parsing & GfNativePlatformBridge', () {
    test('parses v1 and v2 yourtj/window_reserved_regions messages', () {
      final v1 = GfNativeWindowSnapshot.fromMessage(<String, Object?>{
        'width': 466,
        'height': 678,
        'safeArea': <num>[0, 0, 84, 34],
        'occlusions': <List<num>>[
          <num>[382, 0, 84, 190],
        ],
      })!;
      expect(v1.size, const Size(466, 678));
      expect(v1.safeArea, const EdgeInsets.only(right: 84, bottom: 34));
      expect(v1.occlusionRects, const <Rect>[Rect.fromLTWH(382, 0, 84, 190)]);
      expect(v1.divisionRects, isEmpty);
      expect(v1.verticalBarEdge, isNull);
      expect(v1.horizontalSizeClass, GfSizeClass.unspecified);

      final v2 = GfNativeWindowSnapshot.fromMessage(<String, Object?>{
        'width': 951,
        'height': 669,
        'safeArea': <num>[0, 0, 84, 20],
        'occlusions': <List<num>>[
          <num>[867, 0, 84, 150],
        ],
        'divisionRects': <List<num>>[
          <num>[470, 0, 11, 669],
        ],
        'verticalBarEdge': 'leading',
        'horizontalSizeClass': 'regular',
        'verticalSizeClass': 'regular',
        'userInterfaceIdiom': 'phone',
      })!;
      expect(v2.divisionRects, const <Rect>[Rect.fromLTWH(470, 0, 11, 669)]);
      expect(v2.verticalBarEdge, GfVerticalBarEdge.leading);
      expect(v2.horizontalSizeClass, GfSizeClass.regular);
      expect(v2.verticalSizeClass, GfSizeClass.regular);
      expect(v2.userInterfaceIdiom, GfUserInterfaceIdiom.phone);
      expect(
        v2.matchesGeometry(
          const Size(951, 669),
          const EdgeInsets.only(right: 84, bottom: 20),
        ),
        isTrue,
      );
      expect(v2.matchesGeometry(const Size(669, 951), EdgeInsets.zero), isFalse);

      expect(GfNativeWindowSnapshot.fromMessage(null), isNull);
      expect(
        GfNativeWindowSnapshot.fromMessage(<String, Object?>{
          'width': double.nan,
          'height': 669,
          'safeArea': <num>[0, 0, 0, 0],
          'occlusions': <Object?>[],
        }),
        isNull,
      );
    });

    test('parses iOS and Android optical environment messages', () {
      final ios = GfOpticalEnvironment.fromIosMessage(<String, Object?>{
        'reduceTransparency': true,
        'reduceMotion': true,
        'increaseContrast': false,
        'lowPowerMode': true,
        'thermalState': 'fair',
        'iosMajorVersion': 27,
      });
      expect(ios.reduceTransparency, isTrue);
      expect(ios.reduceMotion, isTrue);
      expect(ios.lowPowerMode, isTrue);
      expect(ios.thermalState, GfThermalState.fair);
      expect(ios.iosMajorVersion, 27);
      expect(ios.effectiveReduceMotion, isTrue);

      final android = GfOpticalEnvironment.fromAndroidMessage(<String, Object?>{
        'powerSaveMode': true,
        'thermalState': 'serious',
        'animatorDurationScale': 0.0,
        'androidSdkInt': 35,
      });
      expect(android.lowPowerMode, isTrue);
      expect(android.thermalState, GfThermalState.serious);
      expect(android.animatorDurationScale, 0.0);
      expect(android.androidSdkInt, 35);
      expect(android.effectiveReduceMotion, isTrue);
    });

    test('GfNativePlatformBridge handles iOS/Android channels and safe no-ops', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const StandardMethodCodec codec = StandardMethodCodec();

      // Mock iOS & Android channels.
      const iosWindowChannel = MethodChannel('yourtj/window_reserved_regions');
      const iosOpticalChannel = MethodChannel('yourtj/optical_environment');
      const androidOpticalChannel = MethodChannel(
        'yourtj/android_foldable_optical',
      );
      messenger.setMockMethodCallHandler(iosWindowChannel, (_) async => null);
      messenger.setMockMethodCallHandler(iosOpticalChannel, (_) async => null);
      messenger.setMockMethodCallHandler(
        androidOpticalChannel,
        (_) async => null,
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(iosWindowChannel, null);
        messenger.setMockMethodCallHandler(iosOpticalChannel, null);
        messenger.setMockMethodCallHandler(androidOpticalChannel, null);
      });

      final iosBridge = GfNativePlatformBridge(
        platformOverride: TargetPlatform.iOS,
        isHarmonyOsOverride: false,
        isWebOverride: false,
      );
      iosBridge.start();
      await Future<void>.delayed(Duration.zero);

      await messenger.handlePlatformMessage(
        'yourtj/window_reserved_regions',
        codec.encodeSuccessEnvelope(<String, Object?>{
          'width': 951,
          'height': 669,
          'safeArea': <num>[0, 0, 84, 20],
          'occlusions': <Object?>[],
          'divisionRects': <List<num>>[
            <num>[470, 0, 11, 669],
          ],
          'verticalBarEdge': 'trailing',
        }),
        (_) {},
      );
      await messenger.handlePlatformMessage(
        'yourtj/optical_environment',
        codec.encodeSuccessEnvelope(<String, Object?>{
          'reduceTransparency': false,
          'reduceMotion': false,
          'increaseContrast': false,
          'lowPowerMode': true,
          'thermalState': 'fair',
          'iosMajorVersion': 27,
        }),
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        iosBridge.currentWindowSnapshot?.verticalBarEdge,
        GfVerticalBarEdge.trailing,
      );
      expect(iosBridge.currentWindowSnapshot?.divisionRects.length, 1);
      expect(iosBridge.currentOpticalEnvironment.lowPowerMode, isTrue);
      expect(iosBridge.currentOpticalEnvironment.iosMajorVersion, 27);
      await iosBridge.dispose();

      // Android optical channel.
      final androidBridge = GfNativePlatformBridge(
        platformOverride: TargetPlatform.android,
        isHarmonyOsOverride: false,
        isWebOverride: false,
      );
      androidBridge.start();
      await Future<void>.delayed(Duration.zero);
      await messenger.handlePlatformMessage(
        'yourtj/android_foldable_optical',
        codec.encodeSuccessEnvelope(<String, Object?>{
          'powerSaveMode': true,
          'thermalState': 'serious',
          'animatorDurationScale': 0.0,
          'androidSdkInt': 35,
        }),
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);
      expect(androidBridge.currentOpticalEnvironment.lowPowerMode, isTrue);
      expect(
        androidBridge.currentOpticalEnvironment.thermalState,
        GfThermalState.serious,
      );
      expect(
        androidBridge.currentOpticalEnvironment.effectiveReduceMotion,
        isTrue,
      );
      expect(androidBridge.currentOpticalEnvironment.androidSdkInt, 35);
      await androidBridge.dispose();

      // Unregistered channel degrades cleanly without throwing.
      messenger.setMockMethodCallHandler(iosWindowChannel, null);
      messenger.setMockMethodCallHandler(iosOpticalChannel, null);
      final missingBridge = GfNativePlatformBridge(
        platformOverride: TargetPlatform.iOS,
        isHarmonyOsOverride: false,
        isWebOverride: false,
      );
      missingBridge.start();
      await Future<void>.delayed(Duration.zero);
      expect(missingBridge.currentWindowSnapshot, isNull);
      expect(
        missingBridge.currentOpticalEnvironment,
        GfOpticalEnvironment.defaults,
      );
      await missingBridge.dispose();

      // HarmonyOS stays safely on defaults without subscribing to any channel.
      final ohosBridge = GfNativePlatformBridge(
        platformOverride: TargetPlatform.android,
        isHarmonyOsOverride: true,
        isWebOverride: false,
      );
      ohosBridge.start();
      expect(ohosBridge.currentWindowSnapshot, isNull);
      expect(
        ohosBridge.currentOpticalEnvironment,
        GfOpticalEnvironment.defaults,
      );
      await ohosBridge.dispose();
    });
  });

  group('FoldableLayoutScope and FoldableLayoutMetrics.of', () {
    testWidgets('returns scoped metrics or falls back to MediaQuery context', (
      tester,
    ) async {
      late FoldableLayoutMetrics fallbackMetrics;
      late bool keyboardCrunch;

      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(951, 669),
              viewInsets: EdgeInsets.only(bottom: 240),
              displayFeatures: <DisplayFeature>[
                DisplayFeature(
                  bounds: Rect.fromLTWH(470, 0, 11, 669),
                  type: DisplayFeatureType.hinge,
                  state: DisplayFeatureState.postureFlat,
                ),
              ],
            ),
            child: Builder(
              builder: (BuildContext context) {
                fallbackMetrics = FoldableLayoutMetrics.of(context);
                keyboardCrunch = fallbackMetrics.isLandscapeKeyboardCrunch(
                  context,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(fallbackMetrics.windowClass, GfWindowClass.duoInnerLandscape);
      expect(fallbackMetrics.hingeRect, const Rect.fromLTWH(470, 0, 11, 669));
      expect(keyboardCrunch, isTrue);

      final customMetrics = FoldableLayoutMetrics.resolve(
        size: const Size(466, 678),
        userRailEdgeOverride: GfVerticalBarEdge.leading,
      );
      late FoldableLayoutMetrics scopedMetrics;

      await tester.pumpWidget(
        gfApp(
          FoldableLayoutScope(
            metrics: customMetrics,
            child: Builder(
              builder: (BuildContext context) {
                scopedMetrics = FoldableLayoutMetrics.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(scopedMetrics, equals(customMetrics));
      expect(scopedMetrics.windowClass, GfWindowClass.duoCover);
      expect(scopedMetrics.railEdge, GfVerticalBarEdge.leading);
    });

    testWidgets(
      'GfNativePlatformBridge degrades silently on unregistered channels without FlutterError.reportError',
      (tester) async {
        final List<FlutterErrorDetails> reportedErrors =
            <FlutterErrorDetails>[];
        final prevHandler = FlutterError.onError;
        FlutterError.onError = reportedErrors.add;
        addTearDown(() => FlutterError.onError = prevHandler);

        for (final TargetPlatform platform in const <TargetPlatform>[
          TargetPlatform.android,
          TargetPlatform.iOS,
        ]) {
          final bridge = GfNativePlatformBridge(platformOverride: platform);
          bridge.start();
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await bridge.dispose();
          });
        }

        expect(reportedErrors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
