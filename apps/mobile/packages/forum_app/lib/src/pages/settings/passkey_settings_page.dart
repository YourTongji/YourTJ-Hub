import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passkeys/authenticator.dart';
import 'package:passkeys/types.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../navigation/reading_window.dart';
import '../../providers.dart';
import '../auth/passkey_error_message.dart';
import '../auth/harmony_passkeys.dart';

class PasskeySettingsPage extends ConsumerStatefulWidget {
  const PasskeySettingsPage({super.key});

  @override
  ConsumerState<PasskeySettingsPage> createState() =>
      _PasskeySettingsPageState();
}

class _PasskeySettingsPageState extends ConsumerState<PasskeySettingsPage> {
  bool _loading = true;
  bool _enabled = false;
  bool _totpEnabled = false;
  bool _busy = false;
  String? _error;
  List<PasskeyCredentialSummary> _credentials = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authRepositoryProvider);
      final status = await auth.getPasskeyStatus();
      if (!mounted) return;
      _enabled = status.enabled;
      if (!status.enabled) {
        setState(() => _loading = false);
        return;
      }
      final totp = await ref.read(userRepositoryProvider).getTotpStatus();
      final credentials = await auth.listPasskeyCredentials();
      if (!mounted) return;
      setState(() {
        _totpEnabled = totp.enabled;
        _credentials = credentials;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = resolvePasskeyErrorMessage(
            AppLocalizations.of(context),
            error,
            fallback: AppLocalizations.of(context).commonLoadFailed,
          );
          _loading = false;
        });
      }
    }
  }

  Future<({String password, String totpCode, String name})?> _prompt({
    required String title,
    required bool includeName,
    String initialName = '',
  }) async {
    final l10n = AppLocalizations.of(context);
    final password = TextEditingController();
    final code = TextEditingController();
    final name = TextEditingController(text: initialName);
    try {
      return await showGfAlertDialog<
        ({String password, String totpCode, String name})
      >(
        context,
        builder: (context) => GfAlertDialog(
          title: GfText(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (includeName) ...[
                GfInput(
                  controller: name,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.words,
                    labelText: l10n.settingsPasskeyName,
                  textInputAction: TextInputAction.next,
                  ),
                const SizedBox(height: GfSpace.md),
              ],
              GfInput(
                controller: password,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.password],
                  labelText: l10n.settingsPasskeyPassword,
                textInputAction: _totpEnabled
                    ? TextInputAction.next
                    : TextInputAction.done,
              ),
              if (_totpEnabled) ...[
                const SizedBox(height: GfSpace.md),
                GfInput(
                  controller: code,
                  keyboardType: TextInputType.number,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.oneTimeCode],
                    labelText: l10n.settingsTotpCode,
                  textInputAction: TextInputAction.done,
                ),
              ],
            ],
          ),
          actions: [
            GfButton(
              label: l10n.commonCancel,
              variant: GfButtonVariant.ghost,
              onPressed: () => Navigator.pop(context),
            ),
            GfButton(
              label: l10n.settingsTotpNext,
              onPressed: () {
                if (password.text.isEmpty ||
                    (_totpEnabled && code.text.trim().isEmpty) ||
                    (includeName && name.text.trim().isEmpty)) {
                  return;
                }
                Navigator.pop(context, (
                  password: password.text,
                  totpCode: code.text.trim(),
                  name: name.text.trim(),
                ));
              },
            ),
          ],
        ),
      );
    } finally {
      password.dispose();
      code.dispose();
      name.dispose();
    }
  }

  Future<String> _proof(String password, String code) async {
    final auth = ref.read(authRepositoryProvider);
    final key = await auth.getLoginPublicKey();
    final encrypted = RsaEncryptor().encryptPassword(
      publicKeyPem: key.publicKey,
      password: password,
      serverTs: key.serverTs,
    );
    final result = await auth.reauthenticatePasskeyManagement(
      encryptedPassword: encrypted,
      totpCode: code,
    );
    return result.proof;
  }

  String _paddedBase64Url(String value) =>
      value + ('=' * ((4 - value.length % 4) % 4));

  RegisterRequestType _registrationRequest(Map<String, dynamic> options) {
    final rp = Map<String, dynamic>.from(options['rp'] as Map);
    final user = Map<String, dynamic>.from(options['user'] as Map);
    final rawSelection = options['authenticatorSelection'];
    return RegisterRequestType(
      challenge: options['challenge'] as String,
      relyingParty: RelyingPartyType.fromJson(rp),
      user: UserType.fromJson(<String, dynamic>{
        ...user,
        'id': _paddedBase64Url(user['id'] as String),
      }),
      excludeCredentials:
          (options['excludeCredentials'] as List<dynamic>? ?? const <dynamic>[])
              .map(
                (value) => CredentialType.fromJson(
                  Map<String, dynamic>.from(value as Map),
                ),
              )
              .toList(growable: false),
      authSelectionType: rawSelection is Map
          ? AuthenticatorSelectionType.fromJson(
              Map<String, dynamic>.from(rawSelection),
            )
          : null,
      pubKeyCredParams:
          (options['pubKeyCredParams'] as List<dynamic>? ?? const <dynamic>[])
              .map(
                (value) => PubKeyCredParamType.fromJson(
                  Map<String, dynamic>.from(value as Map),
                ),
              )
              .toList(growable: false),
      timeout: (options['timeout'] as num?)?.toInt(),
      attestation: options['attestation'] as String?,
    );
  }

  Future<void> _addPasskey() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final input = await _prompt(
      title: l10n.settingsPasskeyAdd,
      includeName: true,
    );
    if (input == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final authenticator = PasskeyAuthenticator();
      final availability = authenticator.getAvailability();
      final canAuthenticate = HarmonyPasskeys.isPlatform
          ? await HarmonyPasskeys.isAvailable()
          : kIsWeb
          ? (await availability.web()).hasPasskeySupport
          : switch (defaultTargetPlatform) {
              TargetPlatform.android =>
                (await availability.android()).hasPasskeySupport,
              TargetPlatform.iOS =>
                (await availability.iOS()).hasPasskeySupport,
              _ => false,
            };
      if (!canAuthenticate) {
        throw StateError(l10n.authPasskeyUnavailable);
      }
      final auth = ref.read(authRepositoryProvider);
      final proof = await _proof(input.password, input.totpCode);
      final begin = await auth.beginPasskeyRegistration(proof: proof);
      final credential = HarmonyPasskeys.isPlatform
          ? await HarmonyPasskeys.register(begin.publicKey)
          : (await authenticator.register(
              _registrationRequest(begin.publicKey),
            )).toJson();
      await auth.finishPasskeyRegistration(
        ceremonyId: begin.ceremonyId,
        name: input.name,
        credential: credential,
      );
      await _load();
      if (mounted) showGfToast(context, l10n.settingsPasskeyAdded);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = resolvePasskeyErrorMessage(
            l10n,
            error,
            fallback: l10n.commonLoadFailed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _renamePasskey(PasskeyCredentialSummary credential) async {
    final l10n = AppLocalizations.of(context);
    final input = await _prompt(
      title: l10n.settingsPasskeyRename,
      includeName: true,
      initialName: credential.name,
    );
    if (input == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final proof = await _proof(input.password, input.totpCode);
      await ref
          .read(authRepositoryProvider)
          .renamePasskey(
            proof: proof,
            credentialId: credential.id,
            name: input.name,
          );
      await _load();
      if (mounted) showGfToast(context, l10n.settingsInfoSaved);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = resolvePasskeyErrorMessage(
            l10n,
            error,
            fallback: l10n.commonLoadFailed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revokePasskey(PasskeyCredentialSummary credential) async {
    final l10n = AppLocalizations.of(context);
    final input = await _prompt(
      title: l10n.settingsPasskeyRevoke,
      includeName: false,
    );
    if (input == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final proof = await _proof(input.password, input.totpCode);
      await ref
          .read(authRepositoryProvider)
          .revokePasskey(proof: proof, credentialId: credential.id);
      await _load();
      if (mounted) showGfToast(context, l10n.settingsPasskeyRevoked);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = resolvePasskeyErrorMessage(
            l10n,
            error,
            fallback: l10n.commonLoadFailed,
          ),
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
    final dates = MaterialLocalizations.of(context);
    final note = typography.caption.copyWith(color: colors.textSecondary);
    return ReadingPageWindow(
      maxContentWidth: 720,
      child: Scaffold(
        backgroundColor: colors.canvasGrouped,
        appBar: GfAppBar(
          style: GfAppBarStyle.floatingGlass,
          title: GfText(l10n.settingsPasskeyTitle),
        ),
        body: _loading
            ? const Center(child: GfLoadingIndicator())
            : !_enabled
            ? GfEmpty(
                symbol: 'key-round',
                message: l10n.settingsPasskeyUnavailable,
              )
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.only(
                        top: GfSpace.xs,
                        bottom: GfSpace.xxxl,
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            GfSpace.gutter + GfSpace.lg,
                            0,
                            GfSpace.gutter + GfSpace.lg,
                            GfSpace.md,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GfText(
                                l10n.settingsPasskeyDescription,
                                style: note,
                              ),
                              const SizedBox(height: GfSpace.xs),
                              GfText(
                                l10n.settingsPasskeyBiometricHint,
                                key: const ValueKey('passkey-biometric-hint'),
                                style: note,
                              ),
                              const SizedBox(height: GfSpace.xs),
                              GfText(
                                l10n.settingsPasskeyRevokedHint,
                                style: note,
                              ),
                              if (_totpEnabled) ...[
                                const SizedBox(height: GfSpace.xs),
                                GfText(
                                  l10n.settingsPasskeyReauthHint,
                                  style: note,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              GfSpace.gutter,
                              0,
                              GfSpace.gutter,
                              GfSpace.md,
                            ),
                            child: GfStatusMessage(message: _error!),
                          ),
                        if (_credentials.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: GfSpace.xxl,
                            ),
                            child: GfEmpty(
                              symbol: 'key-round',
                              message: l10n.settingsPasskeyEmpty,
                            ),
                          )
                        else
                          GfListSection(
                            dividerIndent: GfListSection.iconRowIndent,
                            children: [
                              for (final credential in _credentials)
                                GfSettingRow(
                                  symbol: 'key-round',
                                  title: credential.name,
                                  description:
                                      '${l10n.settingsPasskeyAddedAt}: ${dates.formatMediumDate(credential.createdAt.toLocal())}'
                                      '\n${l10n.settingsPasskeyLastUsed}: ${credential.lastUsedAt == null ? l10n.settingsPasskeyNeverUsed : dates.formatMediumDate(credential.lastUsedAt!.toLocal())}'
                                      '\n${credential.backupEligible ? l10n.settingsPasskeySyncCapable : l10n.settingsPasskeyDeviceBound}'
                                      '${credential.backupEligible && credential.backupState ? ' · ${l10n.settingsPasskeyBackedUp}' : ''}',
                                  trailing: GfPopupMenuButton<String>(
                                    enabled: !_busy,
                                    icon: GfSymbol(
                                      'ellipsis',
                                      size: GfIconSize.md,
                                      color: colors.textSecondary,
                                    ),
                                    onSelected: (value) => value == 'rename'
                                        ? _renamePasskey(credential)
                                        : _revokePasskey(credential),
                                    itemBuilder: (_) => [
                                      GfPopupMenuItem(
                                        value: 'rename',
                                        child: GfText(
                                          l10n.settingsPasskeyRename,
                                        ),
                                      ),
                                      GfPopupMenuItem(
                                        value: 'revoke',
                                        destructive: true,
                                        child: GfText(
                                          l10n.settingsPasskeyRevoke,
                                          style: TextStyle(color: colors.error),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            GfSpace.gutter,
                            GfSpace.section,
                            GfSpace.gutter,
                            0,
                          ),
                          child: GfButton(
                            label: l10n.settingsPasskeyAdd,
                            icon: const GfSymbol('plus'),
                            size: GfButtonSize.extraLarge,
                            expanded: true,
                            loading: _busy,
                            onPressed: _busy ? null : _addPasskey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
