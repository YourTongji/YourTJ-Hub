import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../app_config.dart';

const previewStatusUrl =
    'https://github.com/YourTongji/YourTJ-Hub/releases/tag/dev-latest';
const _previewIndexUrl =
    'https://github.com/YourTongji/YourTJ-Hub/releases/download/dev-latest/dev-status.json';

String get previewArtifact => switch (defaultTargetPlatform.name) {
  'iOS' => 'ios',
  'ohos' => 'harmonyos',
  final name => name,
};

enum PreviewValidity { current, building, stale, unknown }

/// Informational only: validity follows the source, never binary identity or QA.
PreviewValidity previewValidity(
  Object? data, {
  required String source,
  required String purpose,
  required String artifact,
  required DateTime now,
}) {
  if (data is Map && data['schema'] == 2) {
    final latest = data['source'];
    final platforms = data['platforms'];
    if (purpose != 'dev' ||
        data['updatedAt'] is! int ||
        latest is! String ||
        !RegExp(r'^[0-9a-f]{40}$').hasMatch(latest) ||
        !RegExp(r'^[0-9a-f]{40}$').hasMatch(source) ||
        platforms is! Map) {
      return PreviewValidity.unknown;
    }
    final ready = platforms[artifact];
    if (ready is! Map ||
        ready['source'] is! String ||
        !RegExp(r'^[0-9a-f]{40}$').hasMatch(ready['source'] as String)) {
      return PreviewValidity.unknown;
    }
    if (ready['source'] != source) return PreviewValidity.stale;
    return latest == source
        ? PreviewValidity.current
        : PreviewValidity.building;
  }
  if (data is! Map ||
      data['schema'] != 1 ||
      data['updatedAt'] is! int ||
      !data.containsKey('active')) {
    return PreviewValidity.unknown;
  }
  final seconds = now.millisecondsSinceEpoch ~/ 1000;
  final age = seconds - (data['updatedAt'] as int);
  if (age < -300 || age > const Duration(hours: 26).inSeconds) {
    return PreviewValidity.unknown;
  }
  final active = data['active'];
  if (active == null) return PreviewValidity.stale;
  if (active is! Map ||
      active['source'] is! String ||
      active['phase'] is! String ||
      active['until'] is! int ||
      active['artifacts'] is! Map ||
      !RegExp(r'^[0-9a-f]{40}$').hasMatch(source)) {
    return PreviewValidity.unknown;
  }
  final artifacts = (active['artifacts'] as Map)[purpose];
  return active['source'] == source &&
          active['phase'] == 'testing' &&
          (active['until'] as int) > seconds &&
          artifacts is List &&
          artifacts.contains(artifact)
      ? PreviewValidity.current
      : PreviewValidity.stale;
}

class PreviewStatusHost extends StatefulWidget {
  const PreviewStatusHost({super.key, required this.child, this.fetchStatus});
  final Widget child;
  final Future<Object?> Function()? fetchStatus;

  @override
  State<PreviewStatusHost> createState() => _PreviewStatusHostState();
}

class _PreviewStatusHostState extends State<PreviewStatusHost>
    with WidgetsBindingObserver {
  PreviewValidity _validity = PreviewValidity.unknown;
  final _client = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 8),
      responseType: ResponseType.plain,
    ),
  );
  Timer? _timer;
  bool _busy = false;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => _check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<Object?> _fetch() async {
    // A separate public client carries no forum credentials or user identity.
    final cancel = CancelToken();
    final response = await _client.get<String>(
      _previewIndexUrl,
      queryParameters: {
        'checked': DateTime.now().millisecondsSinceEpoch ~/ 300000,
      },
      cancelToken: cancel,
      onReceiveProgress: (received, total) {
        if (received > 65536 || total > 65536) {
          cancel.cancel('Status too large');
        }
      },
    );
    return jsonDecode(response.data ?? '');
  }

  Future<void> _check() async {
    if (_busy || !mounted) return;
    _busy = true;
    var validity = PreviewValidity.unknown;
    try {
      validity = previewValidity(
        await (widget.fetchStatus ?? _fetch)(),
        source: AppConfig.sourceSha,
        purpose: AppConfig.environment,
        artifact: previewArtifact,
        now: DateTime.now(),
      );
    } catch (_) {
      // Offline or stale status is unknown, never a pass and never an app lockout.
    } finally {
      _busy = false;
      if (mounted) setState(() => _validity = validity);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _client.close(force: true);
    super.dispose();
  }

  Future<void> _openBuilds() async {
    try {
      await launchUrl(
        Uri.parse(previewStatusUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // The notice and forum stay available even without an external browser.
    }
  }

  Widget _toggle(
    BuildContext context,
    String summary, {
    required bool compact,
  }) {
    final theme = Theme.of(context);
    final summaryColor = _validity == PreviewValidity.stale
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    final environment = AppConfig.isDev ? 'DEV' : 'PROD TEST';
    return Semantics(
      button: true,
      expanded: _expanded,
      child: InkWell(
        key: const Key('preview-status-toggle'),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                flex: compact ? (AppConfig.isDev ? 1 : 2) : 5,
                child: GfText(
                  compact ? environment : AppConfig.previewLabel,
                  semanticsLabel: AppConfig.previewLabel,
                  style: theme.textTheme.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: compact && AppConfig.isDev ? 2 : 3,
                child: GfText(
                  summary,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: summaryColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Icon(_expanded ? Icons.expand_less : Icons.expand_more, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (summary, message) = switch (_validity) {
      PreviewValidity.current => (l10n.previewCurrentLabel, null),
      PreviewValidity.building => (
        l10n.previewBuildingLabel,
        l10n.previewBuildPending,
      ),
      PreviewValidity.stale => (l10n.previewStaleLabel, l10n.previewStale),
      PreviewValidity.unknown => (
        l10n.previewUnknownLabel,
        l10n.previewStatusUnknown,
      ),
    };
    final media = MediaQuery.of(context);
    final available =
        media.size.height - media.padding.vertical - media.viewInsets.bottom;
    // Background status refreshes leave a collapsed notice at the same height.
    // Expanded diagnostics scroll independently even in a short window.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PreviewNoticeSurface(
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Leave at least four touch rows for a landscape editor.
                // A password suggestion sheet can leave just one field of
                // space. Keep SafeArea and the navigator mounted throughout.
                if (media.viewInsets.bottom > 0 &&
                    media.orientation == Orientation.landscape &&
                    available < 5 * GfControl.touch) {
                  return const SizedBox.shrink();
                }
                // Use the width left by SafeArea, not the full window. The
                // notice owns this inset, while routes lay out both panes.
                final metrics = FoldableLayoutScope.maybeOf(context);
                final inset =
                    metrics?.singlePaneInsets(constraints.maxWidth) ??
                    EdgeInsets.zero;
                final compact =
                    constraints.maxWidth - inset.horizontal <
                    media.textScaler.scale(12) * 28;
                return Padding(
                  padding: inset,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _toggle(context, summary, compact: compact),
                      if (_expanded)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: (available / 3).clamp(48, 200),
                          ),
                          child: SingleChildScrollView(
                            primary: false,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (compact)
                                  GfText(
                                    AppConfig.previewLabel,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                  ),
                                if (message != null) GfText(message),
                                TextButton(
                                  onPressed: _openBuilds,
                                  child: GfText(l10n.previewStatusLink),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        // Keep the native window coordinates. Only the top safe area belongs
        // to the notice. Route transitions and glass shadows stop at its edge.
        Expanded(
          child: ClipRect(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: widget.child,
            ),
          ),
        ),
      ],
    );
  }
}

/// On Duo the time and network indicators can straddle the boundary between
/// the notice and a full-screen viewer. Keep the entire backdrop dark while
/// viewing an image, without changing the theme or layout of the Navigator.
class _PreviewNoticeSurface extends StatelessWidget {
  const _PreviewNoticeSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);
    if (theme.brightness == Brightness.light &&
        GfImageViewerVisibility.of(context)) {
      theme = gfThemeData(Brightness.dark);
    }
    return Theme(
      data: theme,
      child: Material(color: theme.colorScheme.surfaceContainer, child: child),
    );
  }
}
