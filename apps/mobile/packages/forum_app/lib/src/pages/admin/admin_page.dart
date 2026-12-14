import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../../l10n/app_localizations.dart';
import '../../navigation/reading_window.dart';
import '../../providers.dart';
import '../../app_locale.dart';
import 'admin_navigation.dart';

/// The complete first-party console shares Web's authorization and forms. The
/// native session is sent once in a header; no credentials enter URL or script.
class AdminPage extends ConsumerStatefulWidget {
  const AdminPage({
    super.key,
    this.target = MobileWebTarget.admin,
    this.campusAuthorizationUrl,
  });
  final MobileWebTarget target;

  /// Native campus uses this view only for the existing-session handoff and
  /// official school login. The callback's first-party redirect returns to Dart.
  final Uri? campusAuthorizationUrl;
  @override
  ConsumerState<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends ConsumerState<AdminPage> {
  // Serialize teardown across route instances so a previous view cannot clear
  // the next one's cookie after it has established a new session.
  static Future<void> _cleanup = Future.value();
  WebViewController? _controller;
  late final AdminNavigation _navigation;
  var _cancel = CancelToken();
  int _progress = 0;
  bool _failed = false;
  bool _downloading = false;
  bool _allowPop = false;
  bool _starting = false;
  bool _schoolStarted = false;
  // True only between the handoff to the school URL and the first approved
  // school navigation. A URL-less cancellation is exempt solely in this
  // window; afterwards the school flow owns its errors and must fail loudly.
  bool _handoffCancellationPending = false;
  // Most recent main-frame navigation target. Android never marks the frame
  // on HTTP errors and WebKit omits the request entirely, so this tracked
  // URL is the only main-frame signal the platform interface exposes.
  Uri? _mainFrameUri;

  @override
  void initState() {
    super.initState();
    _navigation = AdminNavigation(
      Uri.parse(ref.read(apiClientProvider).baseUrl),
    );
    unawaited(_start());
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      if (kIsWeb ||
          (defaultTargetPlatform.name != 'ohos' &&
              ![
                TargetPlatform.android,
                TargetPlatform.iOS,
                TargetPlatform.macOS,
              ].contains(defaultTargetPlatform)) ||
          !_navigation.isSecureOrigin) {
        throw StateError('Unsupported embedded browser origin or platform');
      }
      final schoolUrl = widget.campusAuthorizationUrl;
      if (schoolUrl != null &&
          (widget.target != MobileWebTarget.campus ||
              !_navigation.isSchoolAuthorization(schoolUrl))) {
        throw StateError('Invalid school authorization destination');
      }
      _schoolStarted = false;
      _handoffCancellationPending = false;
      _mainFrameUri = null;
      // A failed previous cleanup is retried before another credential is used.
      await _cleanup.catchError((Object _) {});
      await WebViewCookieManager().clearCookies();
      if (!mounted) return;
      final epoch = ref.read(offlineCacheEpochProvider);
      final token = await ref.read(tokenStorageProvider).read();
      if (!mounted) return;
      if (token == null || token.isEmpty) {
        context.pushReplacement('/login');
        return;
      }
      if (epoch != ref.read(offlineCacheEpochProvider)) return;
      if (_cancel.isCancelled) _cancel = CancelToken();
      final controller = _controller ?? WebViewController();
      _controller = controller;
      await controller.clearCache();
      await controller.clearLocalStorage();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setOnJavaScriptConfirmDialog(
        (request) => _confirm(request.message),
      );
      await controller.setOnJavaScriptAlertDialog((request) async {
        await _confirm(request.message, alert: true);
      });
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onProgress: (value) {
            if (mounted) setState(() => _progress = value);
          },
          onPageStarted: (url) {
            // loadRequest and server redirects never reach
            // onNavigationRequest on Android; onPageStarted is
            // main-frame-only on both platforms.
            final uri = Uri.tryParse(url);
            if (uri != null) _mainFrameUri = uri;
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            // Android only reports main-frame navigations here; iOS marks
            // the frame explicitly.
            if (uri != null && request.isMainFrame) _mainFrameUri = uri;
            return _navigate(request);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true &&
                !_isSchoolHandoffCancellation(error)) {
              _fail();
            }
          },
          onHttpError: (error) {
            // Subresource failures must not blank a working console.
            final uri = error.request?.uri;
            if (uri?.path == '/api/auth/mobile-web-session' ||
                (uri != null &&
                    (uri.path.startsWith('/admin') ||
                        uri.path.startsWith('/moderation')) &&
                    error.response?.statusCode != null &&
                    error.response!.statusCode >= 400)) {
              _fail();
              return;
            }
            final status = error.response?.statusCode ?? 0;
            final frame = _mainFrameUri;
            if (status < 400 || frame == null) return;
            if (uri != null) {
              // Android reports every request here and the platform API
              // carries no frame flag, so only the main frame's own URL may
              // fail the page; any other school URL stays a subresource.
              if (widget.campusAuthorizationUrl != null &&
                  _navigation.isSchoolOrigin(uri) &&
                  _isMainFrame(uri)) {
                _fail();
              }
              return;
            }
            // WebKit omits the request and only surfaces navigation
            // responses (never images or XHR), so the tracked main frame
            // attributes the status.
            final console =
                _navigation.isSameOrigin(frame) &&
                (frame.path == '/api/auth/mobile-web-session' ||
                    frame.path.startsWith('/admin') ||
                    frame.path.startsWith('/moderation'));
            if (console ||
                (widget.campusAuthorizationUrl != null &&
                    _navigation.isSchoolOrigin(frame))) {
              _fail();
            }
          },
        ),
      );
      if (controller.platform is AndroidWebViewController) {
        await (controller.platform as AndroidWebViewController)
            .setOnShowFileSelector((params) async {
              if (!mounted) return [];
              if (params.mode == FileSelectorMode.openMultiple) {
                return (await openFiles())
                    .map((f) => Uri.file(f.path).toString())
                    .toList();
              }
              final file = await openFile();
              return file == null ? [] : [Uri.file(file.path).toString()];
            });
      }
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      setState(() {
        _failed = false;
        _progress = 0;
      });
      final language = resolveAppLocale(
        ref.read(appLocaleProvider),
      ).languageCode;
      await WebViewCookieManager().setCookie(
        WebViewCookie(
          name: 'lang',
          value: language,
          domain: _navigation.origin.host,
          path: '/',
        ),
      );
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      await controller.loadRequest(
        _navigation.origin
            .resolve('/api/auth/mobile-web-session')
            .replace(queryParameters: {'target': widget.target.name}),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept-Language': language,
        },
      );
    } catch (_) {
      _fail();
    } finally {
      _starting = false;
    }
  }

  bool _isSchoolHandoffCancellation(WebResourceError error) {
    // Replacing the first-party redirect with the school URL intentionally
    // cancels the old load. WebKit reports NSURLErrorCancelled (-999) or
    // WebKitErrorFrameLoadInterruptedByPolicyChange (102) for that navigation.
    // Neither invalidates the authorization attempt or the new school page.
    if (!_schoolStarted ||
        widget.campusAuthorizationUrl == null ||
        !const [
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ].contains(defaultTargetPlatform) ||
        !const [-999, 102].contains(error.errorCode)) {
      return false;
    }
    // WebKit can omit the failing URL for a policy cancellation. When present,
    // it must identify our replaced handoff, never a failing school request.
    // Without a URL the cancellation is exempt only inside the handoff window;
    // later school cancellations must surface the retry state instead.
    if (error.url == null) return _handoffCancellationPending;
    final uri = Uri.tryParse(error.url!);
    return uri != null &&
        _navigation.isSameOrigin(uri) &&
        const ['/api/auth/mobile-web-session', '/campus'].contains(uri.path);
  }

  bool _isMainFrame(Uri uri) {
    final frame = _mainFrameUri;
    return frame != null &&
        frame.scheme == uri.scheme &&
        frame.host == uri.host &&
        frame.port == uri.port &&
        frame.path == uri.path &&
        frame.query == uri.query;
  }

  Future<NavigationDecision> _navigate(NavigationRequest request) async {
    final uri = Uri.tryParse(request.url);
    if (uri == null || !mounted) return NavigationDecision.prevent;
    if (widget.campusAuthorizationUrl == null && _navigation.isExport(uri)) {
      if (request.isMainFrame) unawaited(_download(uri));
      return NavigationDecision.prevent;
    }
    if (_navigation.isSameOrigin(uri)) {
      final schoolUrl = widget.campusAuthorizationUrl;
      if (schoolUrl != null && request.isMainFrame && uri.path == '/campus') {
        if (!_schoolStarted && uri.query.isEmpty) {
          _schoolStarted = true;
          _handoffCancellationPending = true;
          // Do not carry the native Bearer header to the school origin.
          unawaited(_controller!.loadRequest(schoolUrl));
        } else if (_schoolStarted &&
            const [
              'ready',
              'failed',
            ].contains(uri.queryParameters['authorization'])) {
          setState(() => _allowPop = true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Navigator.of(
                context,
              ).pop(uri.queryParameters['authorization'] == 'ready');
            }
          });
        }
        return NavigationDecision.prevent;
      }
      if (schoolUrl != null &&
          !const [
            '/api/auth/mobile-web-session',
            '/api/campus/tongji/callback',
          ].contains(uri.path)) {
        return NavigationDecision.prevent;
      }
      if (uri.path == '/login') {
        _fail();
        return NavigationDecision.prevent;
      }
      return NavigationDecision.navigate;
    }
    // School login stays in this private view so the callback retains the
    // original first-party session. The native Bearer is sent only at handoff.
    if (widget.target == MobileWebTarget.campus &&
        _navigation.isSchoolOrigin(uri)) {
      // The school page has taken over: the handoff window is closed, so any
      // later cancellation — even one without a failing URL — is a real
      // school failure and must offer retry.
      _handoffCancellationPending = false;
      return NavigationDecision.navigate;
    }
    if (widget.campusAuthorizationUrl == null &&
        request.isMainFrame &&
        ['https', 'http', 'mailto'].contains(uri.scheme)) {
      // External pages never inherit cookies or the initial Bearer header.
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return NavigationDecision.prevent;
  }

  Future<void> _download(Uri uri) async {
    if (_downloading || _cancel.isCancelled || !_navigation.isExport(uri)) {
      return;
    }
    final epoch = ref.read(offlineCacheEpochProvider);
    final cancellation = _cancel;
    setState(() => _downloading = true);
    Directory? directory;
    try {
      final client = ref.read(apiClientProvider);
      directory = await (await getTemporaryDirectory()).createTemp(
        'yourtj-export-',
      );
      final file = File('${directory.path}/download.tmp');
      final response = await client.dio.download(
        uri.toString(),
        file.path,
        cancelToken: cancellation,
        options: Options(
          followRedirects: false,
          validateStatus: (s) => s == 200,
        ),
      );
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      // Fail closed on a login/error envelope returned with HTTP 200.
      if (response.headers
              .value('content-disposition')
              ?.contains('attachment') !=
          true) {
        throw StateError('Export did not return an attachment');
      }
      final disposition = response.headers.value('content-disposition') ?? '';
      final filename = RegExp(
        r'filename="([a-zA-Z0-9_.-]+)"',
      ).firstMatch(disposition)?.group(1);
      if (filename == null || filename.startsWith('.')) {
        throw StateError('Invalid export filename');
      }
      final exported = await file.rename('${directory.path}/$filename');
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(exported.path)],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (mounted && !cancellation.isCancelled) {
        showGfToast(
          context,
          AppLocalizations.of(context).adminDownloadFailed,
          error: true,
        );
      }
    } finally {
      if (directory != null && await directory.exists()) {
        await directory.delete(recursive: true);
      }
      if (mounted) setState(() => _downloading = false);
    }
  }

  String _title(AppLocalizations l10n) => switch (widget.target) {
    MobileWebTarget.campus =>
      widget.campusAuthorizationUrl == null
          ? l10n.navCampus
          : l10n.campusSchoolLogin,
    MobileWebTarget.admin => l10n.profileAdmin,
    MobileWebTarget.moderation => l10n.profileModeration,
    MobileWebTarget.courseManagement => l10n.coursesManagement,
    MobileWebTarget.courseReviews => l10n.coursesReviewModeration,
  };

  Future<bool> _confirm(String message, {bool alert = false}) async {
    if (!mounted) return false;
    final l10n = AppLocalizations.of(context);
    return await showGfAlertDialog<bool>(
          context,
          builder: (context) => GfAlertDialog(
            title: GfText(_title(l10n)),
            content: SingleChildScrollView(child: GfText(message)),
            actions: [
              if (!alert)
                GfButton(
                  label: l10n.commonCancel,
                  variant: GfButtonVariant.secondary,
                  onPressed: () => Navigator.pop(context, false),
                ),
              GfButton(
                label: l10n.commonConfirm,
                variant: GfButtonVariant.primary,
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _fail() {
    if (mounted) setState(() => _failed = true);
  }

  Future<void> _back() async {
    final controller = _controller;
    if (controller != null && !_failed) {
      try {
        final canGoBack = await controller.canGoBack();
        // Session teardown can replace the controller while history is queried.
        if (!mounted || _controller != controller || _failed) return;
        if (canGoBack) {
          await controller.goBack();
          return;
        }
      } catch (_) {
        if (!mounted || _controller != controller) return;
      }
    }
    if (mounted) {
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.pop();
      });
    }
  }

  void _clearBrowser() {
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    final preceding = _cleanup;
    _cleanup = () async {
      await preceding.catchError((Object _) {});
      Object? failure;
      for (final clear in <Future<void> Function()>[
        // loadHtmlString rejects an empty document, so blank with a minimal
        // non-empty page; failing here would retry the whole cleanup on the
        // next credential use.
        () => controller.loadHtmlString('<!doctype html>'),
        controller.clearLocalStorage,
        controller.clearCache,
        () async {
          await WebViewCookieManager().clearCookies();
        },
      ]) {
        try {
          await clear();
        } catch (error) {
          failure = error;
        }
      }
      if (failure != null) {
        throw StateError('Could not clear embedded browser state');
      }
    }();
    unawaited(_cleanup.catchError((Object _) {}));
  }

  @override
  void dispose() {
    _cancel.cancel();
    _clearBrowser();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen(offlineCacheEpochProvider, (_, _) {
      _cancel.cancel('Session changed');
      _clearBrowser();
      _fail();
    });
    // Embedded web content cannot read iOS reserved regions. Keep the
    // browser mounted at its full safe width, or one pane in book posture.
    return ReadingPageWindow(
      maxContentWidth: double.infinity,
      child: _console(context, l10n),
    );
  }

  Widget _console(BuildContext context, AppLocalizations l10n) {
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_back());
      },
      child: Scaffold(
        appBar: GfAppBar(
          title: GfText(_title(l10n)),
          leading: IconButton(
            icon: const GfSymbol('arrow-left'),
            tooltip: l10n.commonBack,
            onPressed: _back,
          ),
          actions: [
            GfIconButton(
              symbol: 'x',
              tooltip: l10n.commonClose,
              onPressed: () {
                setState(() => _allowPop = true);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) context.pop();
                });
              },
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (_progress < 100 || _downloading)
                LinearProgressIndicator(
                  minHeight: 2,
                  value: _downloading ? null : _progress / 100,
                ),
              Expanded(
                child: _failed
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GfSymbol(
                                'shield-check',
                                size: 48,
                                color: GfTheme.colorsOf(context).textSecondary,
                              ),
                              const SizedBox(height: 16),
                              GfText(
                                widget.campusAuthorizationUrl == null
                                    ? l10n.adminUnavailable
                                    : l10n.commonLoadFailed,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              GfButton(
                                label: l10n.commonRetry,
                                onPressed: _start,
                              ),
                            ],
                          ),
                        ),
                      )
                    : _controller == null
                    ? const Center(child: GfProgressIndicator())
                    : WebViewWidget(controller: _controller!),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
