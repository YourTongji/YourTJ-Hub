import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../apple/apple_sign_in.dart';
import '../../apple/apple_sign_in_button.dart';
import '../../server_messages.dart';
import '../../widgets/status_views.dart';

Future<bool> _openBrowser(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// GitHub/Google connect in the browser; iOS Apple connects using native proof
/// and the current forum session, without matching accounts by email.
class OAuthBindingsSheet extends ConsumerStatefulWidget {
  const OAuthBindingsSheet({
    super.key,
    required this.username,
    required this.googleReady,
    this.appleReady = false,
    this.openBrowser = _openBrowser,
  });
  final String username;
  final bool googleReady;
  final bool appleReady;
  final Future<bool> Function(Uri) openBrowser;
  @override
  ConsumerState<OAuthBindingsSheet> createState() => _OAuthBindingsSheetState();
}

class _OAuthBindingsSheetState extends ConsumerState<OAuthBindingsSheet>
    with WidgetsBindingObserver {
  AsyncValue<Map<String, OAuthBindingPayload>> _bindings = const AsyncLoading();
  bool _busy = false;
  bool _browserOpened = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _browserOpened) {
      _browserOpened = false;
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() => _bindings = const AsyncLoading());
    try {
      final bindings = await ref
          .read(userRepositoryProvider)
          .getOAuthBindings();
      if (mounted && request == _request) {
        setState(() => _bindings = AsyncData(bindings));
      }
    } catch (error, stack) {
      if (mounted && request == _request) {
        setState(() => _bindings = AsyncError(error, stack));
      }
    }
  }

  Future<void> _connect() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final base = Uri.parse(ref.read(apiClientProvider).baseUrl);
      if (!['https', 'http'].contains(base.scheme) ||
          base.host.isEmpty ||
          base.userInfo.isNotEmpty) {
        throw StateError('Invalid site URL');
      }
      _browserOpened = true;
      if (!await widget.openBrowser(base.resolve('/settings?tab=binding'))) {
        _browserOpened = false;
        throw StateError('Could not open browser');
      }
    } catch (error) {
      _browserOpened = false;
      if (mounted) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connectApple() async {
    if (_busy) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    final repository = AuthRepository(ref.read(apiClientProvider));
    setState(() => _busy = true);
    try {
      final proof = await ref.read(appleSignInProvider).authorize();
      if (!mounted ||
          proof == null ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      await repository.appleBind(proof.request);
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        await _load();
      }
    } catch (error) {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unbind(String provider) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(userRepositoryProvider).unbindOAuth(provider);
      if (mounted) await _load();
    } catch (error) {
      if (mounted) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    ref.listen(offlineCacheEpochProvider, (_, _) {
      // The sheet labels one account; never reuse it after a session switch.
      if (mounted) Navigator.pop(context);
    });
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: GfSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GfSheetHeader(
              title: l10n.settingsOAuthBindings,
              trailing: GfIconButton(
                symbol: 'refresh-cw',
                tooltip: l10n.commonRefresh,
                iconSize: 18,
                variant: GfIconButtonVariant.tonal,
                onPressed: _busy ? null : _load,
              ),
            ),
            _bindings.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(GfSpace.xxl),
                child: Center(child: GfLoadingIndicator()),
              ),
              error: (error, _) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: GfSpace.gutter),
                child: GfErrorRetry(
                  message: resolveErrorMessage(l10n, error),
                  onRetry: _load,
                ),
              ),
              data: (bindings) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GfListSection(
                    dividerIndent: GfListSection.iconRowIndent,
                    children: [
                      for (final (key, name, supported) in [
                        ('github', 'GitHub', true),
                        ('google', 'Google', widget.googleReady),
                        if (supportsNativeAppleSignIn ||
                            bindings['apple']?.bound == true)
                          (
                            'apple',
                            'Apple',
                            widget.appleReady && supportsNativeAppleSignIn,
                          ),
                      ])
                        GfSettingRow(
                          symbol: key == 'apple' ? 'key-round' : key,
                          title: name,
                          description: bindings[key]?.bound == true
                              ? l10n.settingsBound
                              : supported
                              ? l10n.settingsUnbound
                              : l10n.settingsOAuthUnavailable,
                          trailing: bindings[key]?.bound == true
                              ? GfButton(
                                  label: l10n.settingsUnbind,
                                  variant: GfButtonVariant.ghost,
                                  size: GfButtonSize.small,
                                  onPressed: _busy ? null : () => _unbind(key),
                                )
                              : null,
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      GfSpace.gutter,
                      GfSpace.lg,
                      GfSpace.gutter,
                      0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (supportsNativeAppleSignIn &&
                            widget.appleReady &&
                            bindings['apple']?.bound != true) ...[
                          AppleSignInButton(
                            onPressed: _busy ? null : _connectApple,
                          ),
                          const SizedBox(height: GfSpace.md),
                        ],
                        GfText(
                          l10n.settingsOAuthBrowserHint(widget.username),
                          textAlign: TextAlign.center,
                          style: typography.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: GfSpace.md),
                        GfButton(
                          label: l10n.settingsOAuthOpenBrowser,
                          icon: const GfSymbol('external-link', size: 18),
                          size: GfButtonSize.large,
                          expanded: true,
                          loading: _busy,
                          onPressed: _busy ? null : _connect,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
