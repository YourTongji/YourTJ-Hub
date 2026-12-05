import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../apple/apple_sign_in.dart';
import '../../apple/apple_sign_in_button.dart';

/// Sign-in choices other than the account/password form.
enum SignInMethod { apple, tongji, google, github }

/// Providers the published login options expose for the current mode.
///
/// Registration creates the account first, so it offers the school identity
/// only; Google, GitHub and Apple belong to the login mode.
List<SignInMethod> availableSignInMethods(
  LoginPageProps options, {
  required bool loginMode,
  bool? nativeAppleAvailable,
}) {
  final bool appleAvailable = nativeAppleAvailable ?? supportsNativeAppleSignIn;
  return <SignInMethod>[
    if (loginMode && options.appleReady && appleAvailable) SignInMethod.apple,
    if (options.tongjiReady) SignInMethod.tongji,
    if (loginMode && options.googleReady) SignInMethod.google,
    if (loginMode && options.githubReady) SignInMethod.github,
  ];
}

/// Secondary sign-in providers behind a short bottom sheet.
///
/// Pops with the chosen [SignInMethod]; the page owns the network flow so the
/// sheet never outlives the choice. Tongji keeps its notice and policy links,
/// which describe that one flow.
class SignInMethodsSheet extends StatelessWidget {
  const SignInMethodsSheet({
    super.key,
    required this.methods,
    required this.termsOfServiceEnabled,
    required this.privacyPolicyEnabled,
  });

  final List<SignInMethod> methods;
  final bool termsOfServiceEnabled;
  final bool privacyPolicyEnabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          GfSpace.gutter,
          GfSpace.lg,
          GfSpace.gutter,
          GfSpace.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            GfText(
              l10n.authSignInMethods,
              style: typography.title2.copyWith(color: colors.textPrimary),
            ),
            const SizedBox(height: GfSpace.md),
            for (final method in methods) ...<Widget>[
              _methodButton(context, l10n, method),
              const SizedBox(height: GfSpace.sm + 2),
            ],
            if (methods.contains(SignInMethod.tongji)) ...<Widget>[
              const SizedBox(height: GfSpace.xs),
              GfText(
                l10n.loginTongjiHint,
                style: typography.caption.copyWith(color: colors.textSecondary),
              ),
              if (termsOfServiceEnabled || privacyPolicyEnabled) ...<Widget>[
                const SizedBox(height: GfSpace.sm),
                GfText(
                  l10n.loginTongjiPolicies,
                  style: typography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                Wrap(
                  children: <Widget>[
                    if (termsOfServiceEnabled)
                      TextButton(
                        onPressed: () => context.push('/terms'),
                        child: GfText(l10n.siteInfoTerms),
                      ),
                    if (privacyPolicyEnabled)
                      TextButton(
                        onPressed: () => context.push('/privacy'),
                        child: GfText(l10n.siteInfoPrivacy),
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _methodButton(
    BuildContext context,
    AppLocalizations l10n,
    SignInMethod method,
  ) {
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    void select() => Navigator.pop(context, method);
    if (method == SignInMethod.apple) {
      return AppleSignInButton(onPressed: select);
    }
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        backgroundColor: colors.surfaceTonal,
        foregroundColor: colors.textPrimary,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        minimumSize: const Size.fromHeight(AppleSignInButton.height),
        padding: const EdgeInsets.symmetric(horizontal: GfSpace.lg),
        textStyle: typography.bodyStrong,
      ),
      icon: method == SignInMethod.tongji
          ? SvgPicture.asset(
              'assets/images/tongji-university.svg',
              width: 28,
              height: 28,
              excludeFromSemantics: true,
              colorFilter: colors.isDark
                  ? ColorFilter.mode(colors.info, BlendMode.srcIn)
                  : null,
            )
          : GfSymbol(method.name, size: 22),
      label: GfText(switch (method) {
        SignInMethod.tongji => l10n.loginTongji,
        SignInMethod.google => l10n.loginGoogle,
        SignInMethod.github => l10n.loginGithub,
        SignInMethod.apple => '',
      }, textAlign: TextAlign.center),
      onPressed: select,
    );
  }
}
