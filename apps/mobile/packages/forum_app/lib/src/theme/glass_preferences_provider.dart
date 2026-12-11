import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

/// Persisted user preference for Liquid Glass clarity (`clear`, `balanced`,
/// `frosted`, `off`), defaulting to [GfGlassClarity.balanced].
class GlassClarityNotifier extends Notifier<GfGlassClarity> {
  static const String prefsKey = 'glass_clarity';
  int _revision = 0;
  bool _disposed = false;
  Future<void> _writes = Future<void>.value();

  @override
  GfGlassClarity build() {
    ref.onDispose(() => _disposed = true);
    _restore();
    return GfGlassClarity.balanced;
  }

  Future<void> _restore() async {
    final int revision = _revision;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (_disposed || revision != _revision) return;
      final String? saved = prefs.getString(prefsKey);
      if (saved == null) return;
      state = GfGlassClarity.values.firstWhere(
        (GfGlassClarity item) => item.name == saved,
        orElse: () => GfGlassClarity.balanced,
      );
    } catch (_) {
      // Keep default silently when local storage is unavailable (e.g. tests).
    }
  }

  void setClarity(GfGlassClarity clarity) {
    _revision++;
    state = clarity;
    _writes = _writes.then((_) async {
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(prefsKey, clarity.name);
      } catch (_) {
        // Persistence errors must never revert the active session choice.
      }
    });
  }

  Future<void> resetToDefault() {
    _revision++;
    state = GfGlassClarity.balanced;
    final Future<void> next = _writes.then((_) async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(prefsKey);
    });
    _writes = next.catchError((_) {});
    return next;
  }
}

final glassClarityProvider =
    NotifierProvider<GlassClarityNotifier, GfGlassClarity>(
      GlassClarityNotifier.new,
    );

/// Persisted user override for the Duo / foldable vertical thumb rail edge.
///
/// `null` (default) means "auto" — follow native `verticalBarEdge` (e.g. iOS
/// 27.1 50/50 Split View mirroring) and fall back to [GfVerticalBarEdge.trailing].
class RailEdgeOverrideNotifier extends Notifier<GfVerticalBarEdge?> {
  static const String prefsKey = 'duo_rail_edge_override';
  int _revision = 0;
  bool _disposed = false;
  Future<void> _writes = Future<void>.value();

  @override
  GfVerticalBarEdge? build() {
    ref.onDispose(() => _disposed = true);
    _restore();
    return null;
  }

  Future<void> _restore() async {
    final int revision = _revision;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (_disposed || revision != _revision) return;
      final String? saved = prefs.getString(prefsKey);
      if (saved == null || saved.isEmpty || saved == 'auto') return;
      for (final GfVerticalBarEdge value in GfVerticalBarEdge.values) {
        if (value.name == saved) {
          state = value;
          return;
        }
      }
    } catch (_) {
      // Keep auto default silently when local storage is unavailable.
    }
  }

  void setEdge(GfVerticalBarEdge? edge) {
    _revision++;
    state = edge;
    _writes = _writes.then((_) async {
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        if (edge == null) {
          await prefs.remove(prefsKey);
        } else {
          await prefs.setString(prefsKey, edge.name);
        }
      } catch (_) {
        // Persistence errors must never revert the active session choice.
      }
    });
  }

  Future<void> resetToDefault() {
    _revision++;
    state = null;
    final Future<void> next = _writes.then((_) async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(prefsKey);
    });
    _writes = next.catchError((_) {});
    return next;
  }
}

final railEdgeOverrideProvider =
    NotifierProvider<RailEdgeOverrideNotifier, GfVerticalBarEdge?>(
      RailEdgeOverrideNotifier.new,
    );

/// Shared native platform bridge subscribing to:
/// - iOS `yourtj/window_reserved_regions`
/// - iOS `yourtj/optical_environment`
/// - Android `yourtj/android_foldable_optical`
///
/// Degrades cleanly to no-op defaults in tests, Web, Desktop, and HarmonyOS.
final nativePlatformBridgeProvider = Provider<GfNativePlatformBridge>((ref) {
  final GfNativePlatformBridge bridge = GfNativePlatformBridge();
  bridge.start();
  ref.onDispose(() {
    unawaited(bridge.dispose());
  });
  return bridge;
});

class NativeWindowSnapshotNotifier extends Notifier<GfNativeWindowSnapshot?> {
  @override
  GfNativeWindowSnapshot? build() {
    final GfNativePlatformBridge bridge = ref.watch(
      nativePlatformBridgeProvider,
    );
    void listener() {
      state = bridge.currentWindowSnapshot;
    }

    bridge.windowSnapshotListenable.addListener(listener);
    ref.onDispose(() {
      bridge.windowSnapshotListenable.removeListener(listener);
    });
    return bridge.currentWindowSnapshot;
  }
}

/// Live native window geometry snapshot (`.occlusion`, `.division`,
/// `verticalBarEdge`, size classes) or `null` when unavailable.
final nativeWindowSnapshotProvider =
    NotifierProvider<NativeWindowSnapshotNotifier, GfNativeWindowSnapshot?>(
      NativeWindowSnapshotNotifier.new,
    );

class OpticalEnvironmentNotifier extends Notifier<GfOpticalEnvironment> {
  @override
  GfOpticalEnvironment build() {
    final GfNativePlatformBridge bridge = ref.watch(
      nativePlatformBridgeProvider,
    );
    void listener() {
      state = bridge.currentOpticalEnvironment;
    }

    bridge.opticalEnvironmentListenable.addListener(listener);
    ref.onDispose(() {
      bridge.opticalEnvironmentListenable.removeListener(listener);
    });
    return bridge.currentOpticalEnvironment;
  }
}

/// Live accessibility, thermal, power-save, and OS-version signals bridged
/// from iOS / Android (or [GfOpticalEnvironment.defaults] elsewhere).
final opticalEnvironmentProvider =
    NotifierProvider<OpticalEnvironmentNotifier, GfOpticalEnvironment>(
      OpticalEnvironmentNotifier.new,
    );

/// Distributes resolved [FoldableLayoutMetrics] and a root hoisted
/// [GfGlassGroup] to the application subtree.
class AppFoldableGlassScope extends ConsumerWidget {
  const AppFoldableGlassScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GfGlassClarity clarity = ref.watch(glassClarityProvider);
    final GfVerticalBarEdge? railEdgeOverride = ref.watch(
      railEdgeOverrideProvider,
    );
    final GfNativeWindowSnapshot? nativeWindow = ref.watch(
      nativeWindowSnapshotProvider,
    );
    final GfOpticalEnvironment opticalEnv = ref.watch(
      opticalEnvironmentProvider,
    );
    final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.fromContext(
      context,
      nativeWindow: nativeWindow,
      opticalEnvironment: opticalEnv,
      userRailEdgeOverride: railEdgeOverride,
      userClarity: clarity,
    );

    return FoldableLayoutScope(
      metrics: metrics,
      child: GfGlassGroup(
        clarity: metrics.clarity,
        tier: metrics.opticalTier,
        reduceTransparency:
            opticalEnv.reduceTransparency || opticalEnv.increaseContrast,
        usesFluidMotion: metrics.usesFluidMotion,
        child: child,
      ),
    );
  }
}
