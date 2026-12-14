import 'dart:async';
import 'dart:math' as math;
import 'dart:ui'
    show DisplayFeature, DisplayFeatureType, ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/gf_glass_theme_extension.dart'
    show GfGlassClarity, GfOpticalTier;

export '../theme/gf_glass_theme_extension.dart'
    show GfGlassClarity, GfOpticalTier;

/// Canonical 5-posture responsive window classification shared across all
/// mobile targets (iPhone Duo, slab iPhones, iPads, Android foldables,
/// HarmonyOS).
enum GfWindowClass {
  /// Narrow phones (`width < 430`) or tall narrow phones
  /// (`width < 580 && height >= 760`).
  compactSlab,

  /// Passport-ratio cover screen or 50/50 Split View half
  /// (`430 <= width < 580 && height < 760`).
  duoCover,

  /// Unfolded foldable portrait or medium portrait tablet
  /// (`580 <= width < 820`).
  duoInnerPortrait,

  /// Unfolded foldable landscape (`820 <= width < 1100`), or wide viewport
  /// downgraded from [largeTablet] when `textScale > 1.4`.
  duoInnerLandscape,

  /// Large tablet / desktop workspace (`width >= 1100 && textScale <= 1.4`).
  largeTablet,
}

/// Edge where the vertical thumb rail or side-pocket action column is anchored.
enum GfVerticalBarEdge { leading, trailing }

/// Horizontal/vertical UIKit size class bridged from iOS.
enum GfSizeClass { compact, regular, unspecified }

/// UIKit user interface idiom bridged from iOS.
enum GfUserInterfaceIdiom { phone, pad, unspecified }

/// Cross-platform thermal pressure level bridged from iOS `ProcessInfo` and
/// Android `PowerManager`.
enum GfThermalState { nominal, fair, serious, critical }

/// Immutable geometry snapshot delivered by `yourtj/window_reserved_regions`.
@immutable
class GfNativeWindowSnapshot {
  const GfNativeWindowSnapshot({
    required this.size,
    required this.safeArea,
    this.occlusionRects = const <Rect>[],
    this.divisionRects = const <Rect>[],
    this.verticalBarEdge,
    this.horizontalSizeClass = GfSizeClass.unspecified,
    this.verticalSizeClass = GfSizeClass.unspecified,
    this.userInterfaceIdiom = GfUserInterfaceIdiom.unspecified,
  });

  final Size size;
  final EdgeInsets safeArea;
  final List<Rect> occlusionRects;
  final List<Rect> divisionRects;

  /// System preferred vertical bar edge (`null` when unspecified).
  final GfVerticalBarEdge? verticalBarEdge;
  final GfSizeClass horizontalSizeClass;
  final GfSizeClass verticalSizeClass;
  final GfUserInterfaceIdiom userInterfaceIdiom;

  /// Parses both v1 (`width`, `height`, `safeArea`, `occlusions`) and v2
  /// (`divisionRects`, `verticalBarEdge`, `horizontalSizeClass`,
  /// `verticalSizeClass`, `userInterfaceIdiom`) payloads from
  /// `yourtj/window_reserved_regions`.
  static GfNativeWindowSnapshot? fromMessage(Object? message) {
    if (message is! Map) return null;
    final Object? width = message['width'];
    final Object? height = message['height'];
    final List<double>? safe = _numbers4(message['safeArea']);
    final List<Rect>? occlusions = _parseRectList(message['occlusions']);
    if (width is! num ||
        height is! num ||
        !width.isFinite ||
        !height.isFinite ||
        width <= 0 ||
        height <= 0 ||
        safe == null ||
        safe.any((double value) => value < 0) ||
        occlusions == null) {
      return null;
    }

    final Object? rawDivisions =
        message['divisionRects'] ?? message['divisions'];
    final List<Rect> divisions = rawDivisions == null
        ? const <Rect>[]
        : (_parseRectList(rawDivisions) ?? const <Rect>[]);

    final Object? rawSizeClasses = message['sizeClasses'];
    final Map<Object?, Object?>? sizeClassesMap = rawSizeClasses is Map
        ? rawSizeClasses
        : null;

    return GfNativeWindowSnapshot(
      size: Size(width.toDouble(), height.toDouble()),
      safeArea: EdgeInsets.fromLTRB(safe[0], safe[1], safe[2], safe[3]),
      occlusionRects: List<Rect>.unmodifiable(occlusions),
      divisionRects: List<Rect>.unmodifiable(divisions),
      verticalBarEdge: _parseVerticalBarEdge(message['verticalBarEdge']),
      horizontalSizeClass: _parseSizeClass(
        message['horizontalSizeClass'] ?? sizeClassesMap?['horizontal'],
      ),
      verticalSizeClass: _parseSizeClass(
        message['verticalSizeClass'] ?? sizeClassesMap?['vertical'],
      ),
      userInterfaceIdiom: _parseIdiom(message['userInterfaceIdiom']),
    );
  }

  /// Returns whether this snapshot still matches Flutter's reported viewport
  /// and safe-area padding within half a logical pixel.
  bool matchesGeometry(Size viewportSize, EdgeInsets viewPadding) {
    bool near(double a, double b) => (a - b).abs() < 0.5;
    return near(size.width, viewportSize.width) &&
        near(size.height, viewportSize.height) &&
        near(safeArea.left, viewPadding.left) &&
        near(safeArea.top, viewPadding.top) &&
        near(safeArea.right, viewPadding.right) &&
        near(safeArea.bottom, viewPadding.bottom);
  }

  GfNativeWindowSnapshot copyWith({
    Size? size,
    EdgeInsets? safeArea,
    List<Rect>? occlusionRects,
    List<Rect>? divisionRects,
    GfVerticalBarEdge? verticalBarEdge,
    bool clearVerticalBarEdge = false,
    GfSizeClass? horizontalSizeClass,
    GfSizeClass? verticalSizeClass,
    GfUserInterfaceIdiom? userInterfaceIdiom,
  }) {
    return GfNativeWindowSnapshot(
      size: size ?? this.size,
      safeArea: safeArea ?? this.safeArea,
      occlusionRects: occlusionRects ?? this.occlusionRects,
      divisionRects: divisionRects ?? this.divisionRects,
      verticalBarEdge: clearVerticalBarEdge
          ? null
          : (verticalBarEdge ?? this.verticalBarEdge),
      horizontalSizeClass: horizontalSizeClass ?? this.horizontalSizeClass,
      verticalSizeClass: verticalSizeClass ?? this.verticalSizeClass,
      userInterfaceIdiom: userInterfaceIdiom ?? this.userInterfaceIdiom,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GfNativeWindowSnapshot &&
        other.size == size &&
        other.safeArea == safeArea &&
        listEquals(other.occlusionRects, occlusionRects) &&
        listEquals(other.divisionRects, divisionRects) &&
        other.verticalBarEdge == verticalBarEdge &&
        other.horizontalSizeClass == horizontalSizeClass &&
        other.verticalSizeClass == verticalSizeClass &&
        other.userInterfaceIdiom == userInterfaceIdiom;
  }

  @override
  int get hashCode => Object.hash(
        size,
        safeArea,
        Object.hashAll(occlusionRects),
        Object.hashAll(divisionRects),
        verticalBarEdge,
        horizontalSizeClass,
        verticalSizeClass,
        userInterfaceIdiom,
      );

  @override
  String toString() =>
      'GfNativeWindowSnapshot(size: $size, safeArea: $safeArea, '
      'occlusions: ${occlusionRects.length}, divisions: ${divisionRects.length}, '
      'verticalBarEdge: $verticalBarEdge, '
      'sizeClasses: ($horizontalSizeClass, $verticalSizeClass), '
      'idiom: $userInterfaceIdiom)';

  static List<double>? _numbers4(Object? value) {
    if (value is! List ||
        value.length != 4 ||
        value.any((Object? item) => item is! num || !item.isFinite)) {
      return null;
    }
    return value.map((Object? item) => (item! as num).toDouble()).toList();
  }

  static List<Rect>? _parseRectList(Object? value) {
    if (value is! List) return null;
    final List<Rect> rects = <Rect>[];
    for (final Object? entry in value) {
      final List<double>? coords = _numbers4(entry);
      if (coords == null || coords[2] < 0 || coords[3] < 0) return null;
      rects.add(Rect.fromLTWH(coords[0], coords[1], coords[2], coords[3]));
    }
    return rects;
  }

  static GfVerticalBarEdge? _parseVerticalBarEdge(Object? value) {
    return switch (value) {
      'leading' => GfVerticalBarEdge.leading,
      'trailing' => GfVerticalBarEdge.trailing,
      _ => null,
    };
  }

  static GfSizeClass _parseSizeClass(Object? value) {
    return switch (value) {
      'compact' => GfSizeClass.compact,
      'regular' => GfSizeClass.regular,
      _ => GfSizeClass.unspecified,
    };
  }

  static GfUserInterfaceIdiom _parseIdiom(Object? value) {
    return switch (value) {
      'phone' => GfUserInterfaceIdiom.phone,
      'pad' => GfUserInterfaceIdiom.pad,
      _ => GfUserInterfaceIdiom.unspecified,
    };
  }
}

/// Immutable accessibility, thermal, power and OS version signals bridged from
/// `yourtj/optical_environment` (iOS) or `yourtj/android_foldable_optical`
/// (Android), with safe no-op defaults on unsupported platforms and tests.
@immutable
class GfOpticalEnvironment {
  const GfOpticalEnvironment({
    this.reduceTransparency = false,
    this.reduceMotion = false,
    this.increaseContrast = false,
    this.lowPowerMode = false,
    this.thermalState = GfThermalState.nominal,
    this.iosMajorVersion,
    this.androidSdkInt,
    this.animatorDurationScale = 1.0,
  });

  static const GfOpticalEnvironment defaults = GfOpticalEnvironment();

  final bool reduceTransparency;
  final bool reduceMotion;
  final bool increaseContrast;
  final bool lowPowerMode;
  final GfThermalState thermalState;
  final int? iosMajorVersion;
  final int? androidSdkInt;
  final double animatorDurationScale;

  /// Effective reduced-motion signal across iOS and Android (`animatorDurationScale == 0`).
  bool get effectiveReduceMotion =>
      reduceMotion || animatorDurationScale <= 0.0;

  static GfOpticalEnvironment fromIosMessage(
    Object? message, {
    GfOpticalEnvironment fallback = defaults,
  }) {
    if (message is! Map) return fallback;
    final Object? rawMajor = message['iosMajorVersion'];
    final int? iosMajor = rawMajor is num && rawMajor.isFinite
        ? rawMajor.toInt()
        : fallback.iosMajorVersion;
    return GfOpticalEnvironment(
      reduceTransparency: _parseBool(
        message['reduceTransparency'],
        fallback.reduceTransparency,
      ),
      reduceMotion: _parseBool(message['reduceMotion'], fallback.reduceMotion),
      increaseContrast: _parseBool(
        message['increaseContrast'],
        fallback.increaseContrast,
      ),
      lowPowerMode: _parseBool(message['lowPowerMode'], fallback.lowPowerMode),
      thermalState: parseThermalState(
        message['thermalState'],
        fallback: fallback.thermalState,
      ),
      iosMajorVersion: iosMajor,
      androidSdkInt: fallback.androidSdkInt,
      animatorDurationScale: fallback.animatorDurationScale,
    );
  }

  static GfOpticalEnvironment fromAndroidMessage(
    Object? message, {
    GfOpticalEnvironment fallback = defaults,
  }) {
    if (message is! Map) return fallback;
    final Object? rawSdk = message['androidSdkInt'];
    final int? sdkInt = rawSdk is num && rawSdk.isFinite
        ? rawSdk.toInt()
        : fallback.androidSdkInt;
    final Object? rawScale = message['animatorDurationScale'];
    final double scale = rawScale is num && rawScale.isFinite && rawScale >= 0
        ? rawScale.toDouble()
        : fallback.animatorDurationScale;
    final bool powerSave = _parseBool(
      message['powerSaveMode'] ?? message['lowPowerMode'],
      fallback.lowPowerMode,
    );
    return GfOpticalEnvironment(
      reduceTransparency: fallback.reduceTransparency,
      reduceMotion: fallback.reduceMotion,
      increaseContrast: fallback.increaseContrast,
      lowPowerMode: powerSave,
      thermalState: parseThermalState(
        message['thermalState'],
        fallback: fallback.thermalState,
      ),
      iosMajorVersion: fallback.iosMajorVersion,
      androidSdkInt: sdkInt,
      animatorDurationScale: scale,
    );
  }

  static GfThermalState parseThermalState(
    Object? value, {
    GfThermalState fallback = GfThermalState.nominal,
  }) {
    return switch (value) {
      'nominal' => GfThermalState.nominal,
      'fair' => GfThermalState.fair,
      'serious' => GfThermalState.serious,
      'critical' => GfThermalState.critical,
      _ => fallback,
    };
  }

  static bool _parseBool(Object? value, bool fallback) =>
      value is bool ? value : fallback;

  GfOpticalEnvironment copyWith({
    bool? reduceTransparency,
    bool? reduceMotion,
    bool? increaseContrast,
    bool? lowPowerMode,
    GfThermalState? thermalState,
    int? iosMajorVersion,
    int? androidSdkInt,
    double? animatorDurationScale,
  }) {
    return GfOpticalEnvironment(
      reduceTransparency: reduceTransparency ?? this.reduceTransparency,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      increaseContrast: increaseContrast ?? this.increaseContrast,
      lowPowerMode: lowPowerMode ?? this.lowPowerMode,
      thermalState: thermalState ?? this.thermalState,
      iosMajorVersion: iosMajorVersion ?? this.iosMajorVersion,
      androidSdkInt: androidSdkInt ?? this.androidSdkInt,
      animatorDurationScale:
          animatorDurationScale ?? this.animatorDurationScale,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GfOpticalEnvironment &&
        other.reduceTransparency == reduceTransparency &&
        other.reduceMotion == reduceMotion &&
        other.increaseContrast == increaseContrast &&
        other.lowPowerMode == lowPowerMode &&
        other.thermalState == thermalState &&
        other.iosMajorVersion == iosMajorVersion &&
        other.androidSdkInt == androidSdkInt &&
        other.animatorDurationScale == animatorDurationScale;
  }

  @override
  int get hashCode => Object.hash(
        reduceTransparency,
        reduceMotion,
        increaseContrast,
        lowPowerMode,
        thermalState,
        iosMajorVersion,
        androidSdkInt,
        animatorDurationScale,
      );

  @override
  String toString() =>
      'GfOpticalEnvironment(reduceTransparency: $reduceTransparency, '
      'reduceMotion: $reduceMotion, increaseContrast: $increaseContrast, '
      'lowPowerMode: $lowPowerMode, thermalState: $thermalState, '
      'iosMajorVersion: $iosMajorVersion, androidSdkInt: $androidSdkInt, '
      'animatorDurationScale: $animatorDurationScale)';
}

/// Platform channel subscriber unifying:
/// - iOS `yourtj/window_reserved_regions`
/// - iOS `yourtj/optical_environment`
/// - Android `yourtj/android_foldable_optical`
///
/// Degrades cleanly to no-op defaults on HarmonyOS, Web, Desktop, older OS
/// versions, and unit tests where native channels are unregistered.
class GfNativePlatformBridge {
  GfNativePlatformBridge({
    EventChannel? windowReservedRegionsChannel,
    EventChannel? iosOpticalEnvironmentChannel,
    EventChannel? androidOpticalChannel,
    this.platformOverride,
    this.isHarmonyOsOverride,
    this.isWebOverride,
  })  : _windowReservedRegionsChannel =
            windowReservedRegionsChannel ?? defaultWindowReservedRegionsChannel,
        _iosOpticalEnvironmentChannel =
            iosOpticalEnvironmentChannel ?? defaultIosOpticalEnvironmentChannel,
        _androidOpticalChannel =
            androidOpticalChannel ?? defaultAndroidOpticalChannel;

  static const EventChannel defaultWindowReservedRegionsChannel =
      EventChannel('yourtj/window_reserved_regions');
  static const EventChannel defaultIosOpticalEnvironmentChannel =
      EventChannel('yourtj/optical_environment');
  static const EventChannel defaultAndroidOpticalChannel =
      EventChannel('yourtj/android_foldable_optical');

  final EventChannel _windowReservedRegionsChannel;
  final EventChannel _iosOpticalEnvironmentChannel;
  final EventChannel _androidOpticalChannel;
  @visibleForTesting
  final TargetPlatform? platformOverride;
  @visibleForTesting
  final bool? isHarmonyOsOverride;
  @visibleForTesting
  final bool? isWebOverride;

  final ValueNotifier<GfNativeWindowSnapshot?> _windowSnapshot =
      ValueNotifier<GfNativeWindowSnapshot?>(null);
  final ValueNotifier<GfOpticalEnvironment> _opticalEnvironment =
      ValueNotifier<GfOpticalEnvironment>(GfOpticalEnvironment.defaults);

  final StreamController<GfNativeWindowSnapshot?> _windowController =
      StreamController<GfNativeWindowSnapshot?>.broadcast();
  final StreamController<GfOpticalEnvironment> _opticalController =
      StreamController<GfOpticalEnvironment>.broadcast();

  final Map<String, _SilentEventSubscription> _subscriptions =
      <String, _SilentEventSubscription>{};
  bool _started = false;
  bool _disposed = false;

  ValueListenable<GfNativeWindowSnapshot?> get windowSnapshotListenable =>
      _windowSnapshot;

  ValueListenable<GfOpticalEnvironment> get opticalEnvironmentListenable =>
      _opticalEnvironment;

  GfNativeWindowSnapshot? get currentWindowSnapshot => _windowSnapshot.value;

  GfOpticalEnvironment get currentOpticalEnvironment =>
      _opticalEnvironment.value;

  Stream<GfNativeWindowSnapshot?> get windowSnapshots =>
      _windowController.stream;

  Stream<GfOpticalEnvironment> get opticalEnvironments =>
      _opticalController.stream;

  bool get _isWeb => isWebOverride ?? kIsWeb;

  bool get _isHarmonyOs =>
      isHarmonyOsOverride ?? (defaultTargetPlatform.name == 'ohos');

  TargetPlatform get _platform => platformOverride ?? defaultTargetPlatform;

  /// Begins listening to applicable native platform channels. Safe to call
  /// multiple times and safe in widget/unit tests.
  void start() {
    if (_started || _disposed) return;
    _started = true;
    if (_isWeb || _isHarmonyOs) return;

    if (_platform == TargetPlatform.iOS) {
      _subscribe(
        _windowReservedRegionsChannel,
        onData: (dynamic event) {
          final GfNativeWindowSnapshot? parsed =
              GfNativeWindowSnapshot.fromMessage(event);
          _emitWindow(parsed);
        },
        onFailure: () => _emitWindow(null),
      );
      _subscribe(
        _iosOpticalEnvironmentChannel,
        onData: (dynamic event) {
          final GfOpticalEnvironment parsed =
              GfOpticalEnvironment.fromIosMessage(
            event,
            fallback: _opticalEnvironment.value,
          );
          _emitOptical(parsed);
        },
        onFailure: () => _emitOptical(GfOpticalEnvironment.defaults),
      );
    } else if (_platform == TargetPlatform.android) {
      _subscribe(
        _androidOpticalChannel,
        onData: (dynamic event) {
          final GfOpticalEnvironment parsed =
              GfOpticalEnvironment.fromAndroidMessage(
            event,
            fallback: _opticalEnvironment.value,
          );
          _emitOptical(parsed);
        },
        onFailure: () => _emitOptical(GfOpticalEnvironment.defaults),
      );
    }
  }

  /// Subscribes using Flutter's standard [EventChannel] wire protocol while
  /// silently absorbing [MissingPluginException] / [PlatformException] (unlike
  /// [EventChannel.receiveBroadcastStream], which forwards listen/cancel errors
  /// straight to [FlutterError.reportError] and breaks widget tests).
  void _subscribe(
    EventChannel channel, {
    required void Function(dynamic event) onData,
    required VoidCallback onFailure,
  }) {
    final _SilentEventSubscription subscription = _SilentEventSubscription(
      channel: channel,
      onData: (dynamic event) {
        if (_disposed) return;
        onData(event);
      },
      onFailure: () {
        if (_disposed) return;
        onFailure();
      },
    );
    _subscriptions[channel.name] = subscription;
    unawaited(subscription.start());
  }

  void _emitWindow(GfNativeWindowSnapshot? snapshot) {
    if (_disposed) return;
    if (_windowSnapshot.value == snapshot) return;
    _windowSnapshot.value = snapshot;
    if (!_windowController.isClosed) {
      _windowController.add(snapshot);
    }
  }

  void _emitOptical(GfOpticalEnvironment environment) {
    if (_disposed) return;
    if (_opticalEnvironment.value == environment) return;
    _opticalEnvironment.value = environment;
    if (!_opticalController.isClosed) {
      _opticalController.add(environment);
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final List<_SilentEventSubscription> active = _subscriptions.values
        .toList();
    _subscriptions.clear();
    for (final _SilentEventSubscription sub in active) {
      await sub.cancel();
    }
    _windowSnapshot.dispose();
    _opticalEnvironment.dispose();
    await _windowController.close();
    await _opticalController.close();
  }
}

class _SilentEventSubscription {
  _SilentEventSubscription({
    required this.channel,
    required this.onData,
    required this.onFailure,
  }) : _methodChannel = MethodChannel(
         channel.name,
         channel.codec,
         channel.binaryMessenger,
       );

  final EventChannel channel;
  final void Function(dynamic event) onData;
  final VoidCallback onFailure;
  final MethodChannel _methodChannel;
  bool _active = false;
  bool _cancelled = false;

  Future<void> start() async {
    if (_cancelled) return;
    channel.binaryMessenger.setMessageHandler(
      channel.name,
      (ByteData? reply) async {
        if (_cancelled || reply == null) return null;
        try {
          onData(channel.codec.decodeEnvelope(reply));
        } on MissingPluginException {
          onFailure();
        } on PlatformException {
          onFailure();
        }
        return null;
      },
    );
    try {
      await _methodChannel.invokeMethod<void>('listen');
      if (_cancelled) {
        channel.binaryMessenger.setMessageHandler(channel.name, null);
        await _invokeCancelSafely();
        return;
      }
      _active = true;
    } on MissingPluginException {
      channel.binaryMessenger.setMessageHandler(channel.name, null);
      onFailure();
    } on PlatformException {
      channel.binaryMessenger.setMessageHandler(channel.name, null);
      onFailure();
    }
  }

  Future<void> cancel() async {
    if (_cancelled) return;
    _cancelled = true;
    channel.binaryMessenger.setMessageHandler(channel.name, null);
    if (_active) {
      _active = false;
      await _invokeCancelSafely();
    }
  }

  Future<void> _invokeCancelSafely() async {
    try {
      await _methodChannel.invokeMethod<void>('cancel');
    } on MissingPluginException {
      // Unregistered native channels on tests or unsupported OSes.
    } on PlatformException {
      // Ignore platform cleanup errors during teardown.
    }
  }
}

/// Canonical resolved layout and optical capability metrics for the current
/// container/window.
@immutable
class FoldableLayoutMetrics {
  const FoldableLayoutMetrics({
    required this.size,
    required this.safeArea,
    required this.windowClass,
    required this.textScale,
    required this.supportsSplitView,
    required this.usesSideThumbRail,
    required this.railEdge,
    required this.railWidth,
    required this.occlusionRects,
    required this.divisionRects,
    required this.hingeRect,
    required this.radialHudTopRightInset,
    required this.opticalTier,
    required this.usesOpticalBlur,
    required this.usesFluidMotion,
    required this.clarity,
    this.opticalEnvironment = GfOpticalEnvironment.defaults,
    this.nativeWindow,
  });

  /// Standard width of the Duo right/left floating thumb rail corridor.
  static const double sideThumbRailCorridorWidth = 88.0;

  /// Standard width of the [GfWindowClass.largeTablet] persistent sidebar.
  static const double largeTabletSidebarWidth = 220.0;

  /// Default horizontal Radial Status HUD clearance on Duo Inner Portrait.
  static const double duoPortraitRadialHudFallbackInset = 150.0;

  /// Minimum `viewInsets.bottom` threshold on [GfWindowClass.duoInnerLandscape]
  /// that triggers keyboard-crunch chrome compaction.
  static const double landscapeKeyboardCrunchThreshold = 120.0;

  /// Android foldable area ceiling (`dp^2`) above which Tier A caps at Tier B.
  static const double androidLargeFoldableTierBCeilingArea = 900000.0;

  final Size size;
  final EdgeInsets safeArea;
  final GfWindowClass windowClass;
  final double textScale;
  final bool supportsSplitView;
  final bool usesSideThumbRail;
  final GfVerticalBarEdge railEdge;
  final double railWidth;
  final List<Rect> occlusionRects;
  final List<Rect> divisionRects;
  final Rect? hingeRect;
  final double radialHudTopRightInset;
  final GfOpticalTier opticalTier;
  final bool usesOpticalBlur;
  final bool usesFluidMotion;
  final GfGlassClarity clarity;
  final GfOpticalEnvironment opticalEnvironment;
  final GfNativeWindowSnapshot? nativeWindow;

  /// Clearance for one column or an action bar on a partially open screen.
  /// Use the wider side after accounting for the outer system safe area.
  /// A surrounding SafeArea may already have consumed that outer edge.
  EdgeInsets singlePaneInsets(double width) {
    final window = nativeWindow;
    if (window == null) return EdgeInsets.zero;
    final gap = verticalDivisionForWidth(
      width,
      minLeading: 0,
      minTrailing: 0,
    );
    if (gap == null) return EdgeInsets.zero;
    final safe = (width - window.size.width).abs() < .5
        ? window.safeArea
        : EdgeInsets.zero;
    return gap.left - safe.left >= width - gap.right - safe.right
        ? EdgeInsets.only(right: width - gap.left)
        : EdgeInsets.only(left: gap.right);
  }

  /// Clamped text-scale factor (`1.0 .. 1.4`) used by responsive sizing rules.
  double get clampedTextScale => textScale.clamp(1.0, 1.4);

  /// Whether the layout should render the persistent 220dp extended sidebar.
  bool get usesExtendedSidebar => windowClass == GfWindowClass.largeTablet;

  /// Width of the extended sidebar on [GfWindowClass.largeTablet] (`0` otherwise).
  double get extendedSidebarWidth =>
      usesExtendedSidebar ? largeTabletSidebarWidth : 0.0;

  /// Whether an active vertical hinge (Book posture) is present.
  bool get hasVerticalHinge =>
      hingeRect != null && hingeRect!.height >= hingeRect!.width;

  /// Whether an active horizontal hinge (Tabletop posture) is present.
  bool get hasHorizontalHinge =>
      hingeRect != null && hingeRect!.width > hingeRect!.height;

  /// The system's active division, expressed in a split's local coordinates.
  ///
  /// Pushed pages can already be inside SafeArea. Match either window width
  /// before translating the origin. Ignore stale rotation snapshots and
  /// nested columns whose origin can't be inferred from the window insets.
  Rect? verticalDivisionForWidth(
    double width, {
    required double minLeading,
    required double minTrailing,
  }) {
    final window = nativeWindow;
    if (window == null || window.divisionRects.isEmpty) return null;
    final removed = window.size.width - width;
    final double origin;
    if (removed.abs() < .5) {
      origin = 0;
    } else if ((removed - window.safeArea.horizontal).abs() < .5) {
      origin = window.safeArea.left;
    } else {
      return null;
    }
    for (final rect in window.divisionRects) {
      if (rect.isEmpty || rect.height <= rect.width) continue;
      final local = rect.translate(-origin, 0);
      if (local.left >= minLeading && width - local.right >= minTrailing) {
        return local;
      }
    }
    return null;
  }

  /// True when on [GfWindowClass.duoInnerLandscape] and the software keyboard
  /// consumes enough vertical height (`viewInsets.bottom > 120`) that chrome
  /// must compact to protect the `>= 280–320 pt` reading viewport.
  bool isLandscapeKeyboardCrunch(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return isLandscapeKeyboardCrunchForInset(bottomInset);
  }

  /// Pure variant of [isLandscapeKeyboardCrunch] for non-BuildContext tests.
  bool isLandscapeKeyboardCrunchForInset(double viewInsetBottom) =>
      windowClass == GfWindowClass.duoInnerLandscape &&
      viewInsetBottom > landscapeKeyboardCrunchThreshold;

  /// Pure PRD §3.2 5-posture breakpoint classifier:
  /// - `compactSlab`: `width < 430` or (`width < 580 && height >= 760`)
  /// - `duoCover`: `430 <= width < 580 && height < 760`
  /// - `duoInnerPortrait`: `580 <= width < 820`
  /// - `duoInnerLandscape`: `820 <= width < 1100`, or `width >= 1100 && textScale > 1.4`
  /// - `largeTablet`: `width >= 1100 && textScale <= 1.4`
  static GfWindowClass resolveWindowClass(
    Size size, {
    double textScale = 1.0,
  }) {
    final double width = size.width;
    final double height = size.height;
    final double effectiveScale =
        textScale.isFinite && textScale > 0 ? textScale : 1.0;

    if (width < 430 || (width < 580 && height >= 760)) {
      return GfWindowClass.compactSlab;
    }
    if (width < 580) {
      return GfWindowClass.duoCover;
    }
    if (width < 820) {
      return GfWindowClass.duoInnerPortrait;
    }
    if (width >= 1100 && effectiveScale <= 1.4) {
      return GfWindowClass.largeTablet;
    }
    return GfWindowClass.duoInnerLandscape;
  }

  /// Resolves a complete [FoldableLayoutMetrics] snapshot from explicit inputs.
  static FoldableLayoutMetrics resolve({
    required Size size,
    EdgeInsets safeArea = EdgeInsets.zero,
    double textScale = 1.0,
    GfNativeWindowSnapshot? nativeWindow,
    GfOpticalEnvironment opticalEnvironment = GfOpticalEnvironment.defaults,
    List<DisplayFeature> displayFeatures = const <DisplayFeature>[],
    GfVerticalBarEdge? userRailEdgeOverride,
    GfGlassClarity userClarity = GfGlassClarity.balanced,
    bool highContrast = false,
    bool disableAnimations = false,
    bool accessibleNavigation = false,
    TargetPlatform? platform,
    bool? isHarmonyOs,
    bool? shaderSupported,
    bool isWeb = kIsWeb,
  }) {
    final double normalizedTextScale =
        textScale.isFinite && textScale > 0 ? textScale : 1.0;
    final GfWindowClass windowClass = resolveWindowClass(
      size,
      textScale: normalizedTextScale,
    );
    final bool supportsSplitView =
        windowClass == GfWindowClass.duoInnerLandscape ||
        windowClass == GfWindowClass.largeTablet;
    final bool usesSideThumbRail =
        windowClass == GfWindowClass.duoInnerLandscape;
    final double railWidth = usesSideThumbRail
        ? sideThumbRailCorridorWidth
        : 0.0;
    final GfVerticalBarEdge railEdge =
        userRailEdgeOverride ??
        nativeWindow?.verticalBarEdge ??
        GfVerticalBarEdge.trailing;

    final List<Rect> occlusionRects = List<Rect>.unmodifiable(
      nativeWindow?.occlusionRects ?? const <Rect>[],
    );

    final List<Rect> mergedDivisions = _mergeDivisionRects(
      nativeDivisions: nativeWindow?.divisionRects ?? const <Rect>[],
      displayFeatures: displayFeatures,
    );
    final Rect? hingeRect = _primaryHingeRect(mergedDivisions);

    final double radialHudTopRightInset = _resolveRadialHudTopRightInset(
      size: size,
      safeArea: safeArea,
      windowClass: windowClass,
      railEdge: railEdge,
      railWidth: railWidth,
      occlusionRects: occlusionRects,
      nativeWindow: nativeWindow,
    );

    final bool forceOpaque =
        opticalEnvironment.reduceTransparency ||
        opticalEnvironment.increaseContrast ||
        highContrast;
    final GfGlassClarity resolvedClarity = forceOpaque
        ? GfGlassClarity.off
        : (accessibleNavigation &&
                (userClarity == GfGlassClarity.clear ||
                    userClarity == GfGlassClarity.balanced)
            ? GfGlassClarity.frosted
            : userClarity);

    final bool usesFluidMotion =
        !disableAnimations && !opticalEnvironment.effectiveReduceMotion;

    final TargetPlatform resolvedPlatform = platform ?? defaultTargetPlatform;
    final bool resolvedHarmony =
        isHarmonyOs ?? (resolvedPlatform.name == 'ohos');
    final bool resolvedShaderSupported =
        shaderSupported ?? ImageFilter.isShaderFilterSupported;

    final GfOpticalTier opticalTier = _resolveOpticalTier(
      size: size,
      platform: resolvedPlatform,
      isHarmonyOs: resolvedHarmony,
      isWeb: isWeb,
      shaderSupported: resolvedShaderSupported,
      opticalEnvironment: opticalEnvironment,
      clarity: resolvedClarity,
      forceOpaque: forceOpaque,
    );

    final bool usesOpticalBlur =
        opticalTier != GfOpticalTier.tierC &&
        resolvedClarity != GfGlassClarity.off;

    return FoldableLayoutMetrics(
      size: size,
      safeArea: safeArea,
      windowClass: windowClass,
      textScale: normalizedTextScale,
      supportsSplitView: supportsSplitView,
      usesSideThumbRail: usesSideThumbRail,
      railEdge: railEdge,
      railWidth: railWidth,
      occlusionRects: occlusionRects,
      divisionRects: mergedDivisions,
      hingeRect: hingeRect,
      radialHudTopRightInset: radialHudTopRightInset,
      opticalTier: opticalTier,
      usesOpticalBlur: usesOpticalBlur,
      usesFluidMotion: usesFluidMotion,
      clarity: resolvedClarity,
      opticalEnvironment: opticalEnvironment,
      nativeWindow: nativeWindow,
    );
  }

  /// Resolves [FoldableLayoutMetrics] directly from ambient [MediaQuery] and
  /// platform defaults (fallback when no [FoldableLayoutScope] ancestor exists).
  static FoldableLayoutMetrics fromContext(
    BuildContext context, {
    Size? sizeOverride,
    GfNativeWindowSnapshot? nativeWindow,
    GfOpticalEnvironment opticalEnvironment = GfOpticalEnvironment.defaults,
    GfVerticalBarEdge? userRailEdgeOverride,
    GfGlassClarity userClarity = GfGlassClarity.balanced,
    bool? shaderSupported,
  }) {
    final MediaQueryData media = MediaQuery.of(context);
    final Size resolvedSize = sizeOverride ?? media.size;
    final double textScale = media.textScaler.scale(16.0) / 16.0;
    return resolve(
      size: resolvedSize,
      safeArea: media.viewPadding,
      textScale: textScale,
      nativeWindow: nativeWindow,
      opticalEnvironment: opticalEnvironment,
      displayFeatures: media.displayFeatures,
      userRailEdgeOverride: userRailEdgeOverride,
      userClarity: userClarity,
      highContrast: media.highContrast,
      disableAnimations: media.disableAnimations,
      accessibleNavigation: media.accessibleNavigation,
      shaderSupported: shaderSupported,
    );
  }

  /// Returns the nearest [FoldableLayoutScope] metrics, falling back to
  /// [FoldableLayoutMetrics.fromContext] when no scope is mounted above.
  static FoldableLayoutMetrics of(BuildContext context) {
    return FoldableLayoutScope.maybeOf(context) ?? fromContext(context);
  }

  static List<Rect> _mergeDivisionRects({
    required List<Rect> nativeDivisions,
    required List<DisplayFeature> displayFeatures,
  }) {
    final List<Rect> result = <Rect>[];
    for (final Rect rect in nativeDivisions) {
      if (rect.width > 0 || rect.height > 0) {
        result.add(rect);
      }
    }
    for (final DisplayFeature feature in displayFeatures) {
      final bool isFoldOrHinge =
          feature.type == DisplayFeatureType.hinge ||
          feature.type == DisplayFeatureType.fold;
      if (!isFoldOrHinge) continue;
      final Rect bounds = feature.bounds;
      if (bounds.width <= 0 && bounds.height <= 0) continue;
      final bool duplicate = result.any(
        (Rect existing) =>
            (existing.left - bounds.left).abs() < 1.0 &&
            (existing.top - bounds.top).abs() < 1.0 &&
            (existing.right - bounds.right).abs() < 1.0 &&
            (existing.bottom - bounds.bottom).abs() < 1.0,
      );
      if (!duplicate) {
        result.add(bounds);
      }
    }
    return List<Rect>.unmodifiable(result);
  }

  static Rect? _primaryHingeRect(List<Rect> divisions) {
    if (divisions.isEmpty) return null;
    Rect primary = divisions.first;
    double bestSpan = math.max(primary.width, primary.height);
    for (var i = 1; i < divisions.length; i++) {
      final Rect candidate = divisions[i];
      final double span = math.max(candidate.width, candidate.height);
      if (span > bestSpan) {
        primary = candidate;
        bestSpan = span;
      }
    }
    return primary;
  }

  /// A horizontal status bar can coexist with a right-hand HUD. Its height
  /// belongs to the top inset and must never turn into a horizontal offset.
  static bool isTrailingOcclusion(Rect rect, double width) =>
      !rect.isEmpty &&
      rect.right >= width - 240 &&
      !(rect.left <= .5 && rect.right >= width - .5);

  /// A rotated cover can be in the same width class as the inner portrait
  /// display. Only reserve the portrait HUD when the window is actually tall.
  static bool usesPortraitHudFallback(
    Size size,
    GfWindowClass windowClass,
    GfNativeWindowSnapshot? nativeWindow,
  ) =>
      windowClass == GfWindowClass.duoInnerPortrait &&
      size.height > size.width &&
      nativeWindow?.userInterfaceIdiom == GfUserInterfaceIdiom.phone;

  static double _resolveRadialHudTopRightInset({
    required Size size,
    required EdgeInsets safeArea,
    required GfWindowClass windowClass,
    required GfVerticalBarEdge railEdge,
    required double railWidth,
    required List<Rect> occlusionRects,
    required GfNativeWindowSnapshot? nativeWindow,
  }) {
    double inset = safeArea.right;
    for (final Rect rect in occlusionRects) {
      if (rect.top < 120 && isTrailingOcclusion(rect, size.width)) {
        final double clearance = (size.width - rect.left).clamp(
          0.0,
          size.width * 0.5,
        );
        if (clearance > inset) inset = clearance;
      }
    }
    if (windowClass == GfWindowClass.duoInnerLandscape &&
        railEdge == GfVerticalBarEdge.trailing) {
      inset = math.max(inset, railWidth);
    } else if (usesPortraitHudFallback(size, windowClass, nativeWindow)) {
      inset = math.max(inset, duoPortraitRadialHudFallbackInset);
    }
    return inset;
  }

  static GfOpticalTier _resolveOpticalTier({
    required Size size,
    required TargetPlatform platform,
    required bool isHarmonyOs,
    required bool isWeb,
    required bool shaderSupported,
    required GfOpticalEnvironment opticalEnvironment,
    required GfGlassClarity clarity,
    required bool forceOpaque,
  }) {
    if (isHarmonyOs ||
        isWeb ||
        forceOpaque ||
        clarity == GfGlassClarity.off ||
        opticalEnvironment.lowPowerMode ||
        opticalEnvironment.thermalState == GfThermalState.serious ||
        opticalEnvironment.thermalState == GfThermalState.critical) {
      return GfOpticalTier.tierC;
    }

    GfOpticalTier tier;
    if (platform == TargetPlatform.iOS) {
      final int? iosMajor = opticalEnvironment.iosMajorVersion;
      if (iosMajor != null && iosMajor < 26) {
        tier = GfOpticalTier.tierB;
      } else {
        tier = shaderSupported ? GfOpticalTier.tierA : GfOpticalTier.tierB;
      }
    } else if (platform == TargetPlatform.android) {
      final int? sdk = opticalEnvironment.androidSdkInt;
      if (sdk != null && sdk < 29) {
        return GfOpticalTier.tierC;
      }
      final double area = size.width * size.height;
      if (area > androidLargeFoldableTierBCeilingArea) {
        tier = GfOpticalTier.tierB;
      } else if (sdk != null && sdk >= 34 && shaderSupported) {
        tier = GfOpticalTier.tierA;
      } else {
        tier = GfOpticalTier.tierB;
      }
    } else {
      tier = shaderSupported ? GfOpticalTier.tierA : GfOpticalTier.tierB;
    }

    if (clarity == GfGlassClarity.frosted ||
        opticalEnvironment.thermalState == GfThermalState.fair ||
        !shaderSupported) {
      if (tier == GfOpticalTier.tierA) {
        tier = GfOpticalTier.tierB;
      }
    }
    return tier;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FoldableLayoutMetrics &&
        other.size == size &&
        other.safeArea == safeArea &&
        other.windowClass == windowClass &&
        other.textScale == textScale &&
        other.supportsSplitView == supportsSplitView &&
        other.usesSideThumbRail == usesSideThumbRail &&
        other.railEdge == railEdge &&
        other.railWidth == railWidth &&
        listEquals(other.occlusionRects, occlusionRects) &&
        listEquals(other.divisionRects, divisionRects) &&
        other.hingeRect == hingeRect &&
        other.radialHudTopRightInset == radialHudTopRightInset &&
        other.opticalTier == opticalTier &&
        other.usesOpticalBlur == usesOpticalBlur &&
        other.usesFluidMotion == usesFluidMotion &&
        other.clarity == clarity &&
        other.opticalEnvironment == opticalEnvironment &&
        other.nativeWindow == nativeWindow;
  }

  @override
  int get hashCode => Object.hash(
        size,
        safeArea,
        windowClass,
        textScale,
        supportsSplitView,
        usesSideThumbRail,
        railEdge,
        railWidth,
        Object.hashAll(occlusionRects),
        Object.hashAll(divisionRects),
        hingeRect,
        radialHudTopRightInset,
        opticalTier,
        usesOpticalBlur,
        usesFluidMotion,
        clarity,
        opticalEnvironment,
        nativeWindow,
      );

  @override
  String toString() =>
      'FoldableLayoutMetrics(class: $windowClass, size: $size, '
      'split: $supportsSplitView, rail: $usesSideThumbRail ($railEdge, $railWidth), '
      'hinge: $hingeRect, hudTopRight: $radialHudTopRightInset, '
      'tier: $opticalTier, clarity: $clarity, blur: $usesOpticalBlur, '
      'fluidMotion: $usesFluidMotion)';
}

/// Inherited scope distributing resolved [FoldableLayoutMetrics] to a subtree.
class FoldableLayoutScope extends InheritedWidget {
  const FoldableLayoutScope({
    super.key,
    required this.metrics,
    required super.child,
  });

  final FoldableLayoutMetrics metrics;

  static FoldableLayoutMetrics? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<FoldableLayoutScope>()
        ?.metrics;
  }

  static FoldableLayoutMetrics of(BuildContext context) {
    return FoldableLayoutMetrics.of(context);
  }

  @override
  bool updateShouldNotify(FoldableLayoutScope oldWidget) =>
      metrics != oldWidget.metrics;
}
