import 'dart:convert';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'navigation/session_overlays.dart';
import 'navigation/account_return.dart';
import 'analytics/analytics_host.dart';
import 'router.dart';
import 'private_notes.dart';
import 'reward_activity.dart';
import 'app_locale.dart';
import 'external_link_policy.dart';
import 'site_theme.dart';
import 'theme_mode.dart';
import 'theme/glass_preferences_provider.dart';
import 'navigation_style.dart';
import 'push/push_service.dart';
import 'reading_preferences.dart';
import 'startup_experience.dart';
import 'updates/update_host.dart';
import 'updates/preview_status.dart';
import 'providers.dart';
import 'apple/apple_sign_in.dart';
import 'widgets/app_system_ui_overlay.dart';
import 'widgets/media_image_failure.dart';
import 'app_config.dart';
import 'current_user.dart';
import 'storage/media_host.dart';
import 'storage/storage_providers.dart';
import 'storage/storage_gate.dart';

/// yourtj 移动端根应用。
///
/// 主题严格来自 ui_kit 设计 token(web tokens.css 的 1:1 镜像),
/// light/dark 双主题,默认跟随系统,设置页可手动切换。
class GfApp extends ConsumerWidget {
  const GfApp({super.key, this.locale});

  /// 强制语言(测试用);null 时使用设备内语言偏好或跟随系统。
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    GfGlassShaderCache.ensurePreloading();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final ThemeMode mode = ref.watch(themeModeProvider);
    final storageReady = ref.watch(storageReadyProvider);
    final GfRuntimeTheme? runtime = storageReady
        ? ref.watch(
            siteThemeProvider.select((s) => s.following ? s.runtime : null),
          )
        : null;
    final bootstrap = ref.watch(storageBootstrapProvider);
    // 外链免确认白名单（issue #1200）：随应用启动拉取一次并写入
    // LinkNavigation；失败静默保留当前清单。
    ref.watch(externalLinkPolicyProvider);
    // Start before storage/bootstrap gates; the stream retains a cold-start
    // return until AccountReturnHost can navigate after the gates are ready.
    ref.watch(accountReturnLinksProvider);
    final reset = ref.watch(storageResetStateProvider);
    // The brand layer holds on top of the storage gate until local data is
    // prepared, so cold start shows one waiting surface instead of two. The
    // failed branch mirrors StorageGate: a refreshing value may carry an old
    // error, so only a settled error counts.
    final storageLoading = bootstrap.isLoading || reset?.isLoading == true;
    final readiness = storageReady
        ? StartupReadiness.ready
        : (!storageLoading && (bootstrap.hasError || reset?.hasError == true))
        ? StartupReadiness.failed
        : StartupReadiness.loading;

    return MaterialApp.router(
      title: 'YourTJ',
      debugShowCheckedModeBanner: false,
      // 站点主题同步：runtime 覆盖为 null 时回退内置 tokens.json 镜像主题。
      theme: gfThemeData(
        Brightness.light,
        overrides: runtime?.light,
        disableAnimations: disableAnimations,
      ),
      darkTheme: gfThemeData(
        Brightness.dark,
        overrides: runtime?.dark,
        disableAnimations: disableAnimations,
      ),
      themeMode: mode,
      themeAnimationDuration: GfMotion.duration(context, GfMotion.layout),
      themeAnimationCurve: GfMotion.layoutCurve,
      routerConfig: appRouter,
      builder: (context, child) => AppTextScaleScope(
        child: AppNavigationStyleScope(
          child: AppFoldableGlassScope(
            child: AppSystemUiOverlay(
              child: StartupExperience(
                readiness: readiness,
                child: StorageGate(
                  child: _AppBusinessHosts(
                    child: AppConfig.preview
                        ? PreviewStatusHost(
                            child: child ?? const SizedBox.shrink(),
                          )
                        : child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      // The same four languages as Web, resolved without a locale flash on switching.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale ?? ref.watch(appLocaleProvider),
      localeListResolutionCallback: (locales, supported) =>
          resolveAppLocale(locale ?? ref.read(appLocaleProvider), locales),
    );
  }
}

/// No business bootstrap, navigation listeners or writable feature hosts run
/// before StorageGate has completed recovery.
class _AppBusinessHosts extends ConsumerWidget {
  const _AppBusinessHosts({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mediaRepository = ref.watch(mediaRepositoryProvider);
    final user = ref.watch(currentUserProvider);
    final origin = Uri.parse(
      AppConfig.apiBaseUrl.isNotEmpty
          ? AppConfig.apiBaseUrl
          : GfApiClient.defaultBaseUrl,
    ).origin;
    final epoch = ref.watch(offlineCacheEpochProvider);
    // Public media is origin-scoped and does not vary by UI language or initial
    // cold-start token resolution. Session changes (logout, 401, account switch,
    // reset) advance offlineCacheEpochProvider, fencing in-flight loads and
    // clearing decoded frames without causing a cold-start cache wipe.
    final mediaScope = jsonEncode([origin, epoch]);
    final canRetryPrivateUpload =
        !user.isLoading && !user.hasError && user.valueOrNull != null;

    // Restore opted-in native delivery and notification navigation.
    ref.watch(pushBootstrapProvider);
    ref.watch(rewardActivityProvider);
    ref.watch(appleAuthBootstrapProvider);
    ref.listen(scheduleWidgetLinkProvider, (_, next) {
      final uri = next.valueOrNull;
      if (uri?.scheme == 'yourtj' && uri?.host == 'campus') {
        ref.read(scheduleWidgetEntryProvider.notifier).state++;
        appRouter.go('/campus');
      }
    });

    return AccountReturnHost(
      router: appRouter,
      child: MediaHost(
        repository: mediaRepository,
        scopeKey: mediaScope,
        apiOrigin: origin,
        readAccessToken: canRetryPrivateUpload
            ? ref.read(tokenStorageProvider).read
            : null,
        imageErrorBuilder: mediaImageFailure,
        child: MobileUpdateHost(
          key: appUpdateHostKey,
          navigatorKey: appNavigatorKey,
          child: SessionOverlayHost(
            registry: appSessionOverlays,
            child: AnalyticsHost(
              router: appRouter,
              child: PrivateNotesHost(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
