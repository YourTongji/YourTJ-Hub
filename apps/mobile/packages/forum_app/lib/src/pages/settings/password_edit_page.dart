import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../server_messages.dart';
import '../../widgets/confirm_discard_edit.dart';

class PasswordEditPage extends StatefulWidget {
  const PasswordEditPage({super.key, required this.onSave});
  final Future<void> Function(String oldPassword, String newPassword) onSave;
  @override
  State<PasswordEditPage> createState() => _PasswordEditPageState();
}

class _PasswordEditPageState extends State<PasswordEditPage> {
  final _form = GlobalKey<FormState>();
  final _old = TextEditingController();
  final _next = TextEditingController();
  bool _saving = false, _allowPop = false, _closing = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _old.addListener(_edited);
    _next.addListener(_edited);
  }

  void _edited() => setState(() {});

  @override
  void dispose() {
    _old.dispose();
    _next.dispose();
    super.dispose();
  }

  void _pop(bool saved) {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, saved);
    });
  }

  Future<void> _close() async {
    if (_saving || _closing) return;
    _closing = true;
    final leave =
        (_old.text.isEmpty && _next.text.isEmpty) ||
        await confirmDiscardEdit(context);
    _closing = false;
    if (mounted && leave) _pop(false);
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_old.text, _next.text);
      if (mounted) _pop(true);
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              _error = resolveErrorMessage(AppLocalizations.of(context), error),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    return PopScope(
      canPop:
          _allowPop || (!_saving && _old.text.isEmpty && _next.text.isEmpty),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: colors.canvasGrouped,
        appBar: GfAppBar(
          title: GfText(l.settingsChangePassword),
          backgroundColor: colors.canvasGrouped,
          showDivider: false,
          leading: GfIconButton(
            symbol: 'chevron-left',
            iconSize: GfIconSize.lg,
            color: colors.textPrimary,
            tooltip: l.commonBack,
            onPressed: _saving ? null : _close,
          ),
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      GfSpace.gutter,
                      GfSpace.md,
                      GfSpace.gutter,
                      GfSpace.xxxl,
                    ),
                    children: [
                      GfListSection(
                        margin: EdgeInsets.zero,
                        children: [
                          _PasswordFieldRow(
                            fieldKey: const Key('settings-old-password'),
                            label: l.settingsCurrentPassword,
                            controller: _old,
                            enabled: !_saving,
                            autofillHints: const [AutofillHints.password],
                            textInputAction: TextInputAction.next,
                            validator: (value) => value == null || value.isEmpty
                                ? l.settingsFillComplete
                                : null,
                          ),
                          _PasswordFieldRow(
                            fieldKey: const Key('settings-new-password'),
                            label: l.authNewPassword,
                            controller: _next,
                            enabled: !_saving,
                            autofillHints: const [AutofillHints.newPassword],
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _save(),
                            validator: (value) => value == null || value.isEmpty
                                ? l.settingsFillComplete
                                : null,
                          ),
                        ],
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: GfSpace.lg),
                          child: Semantics(
                            liveRegion: true,
                            child: GfAlert(
                              tone: GfTone.error,
                              symbol: 'circle-alert',
                              child: GfText(
                                _error!,
                                key: const Key('password-save-error'),
                                style: TextStyle(color: colors.error),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: GfSpace.section),
                      GfButton(
                        label: l.commonSave,
                        size: GfButtonSize.extraLarge,
                        expanded: true,
                        loading: _saving,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordFieldRow extends StatefulWidget {
  const _PasswordFieldRow({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.enabled,
    required this.autofillHints,
    required this.textInputAction,
    this.onFieldSubmitted,
    this.validator,
  });

  final Key fieldKey;
  final String label;
  final TextEditingController controller;
  final bool enabled;
  final Iterable<String> autofillHints;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final FormFieldValidator<String>? validator;

  @override
  State<_PasswordFieldRow> createState() => _PasswordFieldRowState();
}

class _PasswordFieldRowState extends State<_PasswordFieldRow> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    return InkWell(
      onTap: widget.enabled ? _focus.requestFocus : null,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          GfSpace.lg,
          10,
          GfSpace.lg,
          GfSpace.sm,
        ),
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GfText(
                widget.label,
                style: typography.caption.copyWith(
                  fontWeight: FontWeight.w500,
                  color: _focus.hasFocus
                      ? colors.primary
                      : colors.textSecondary,
                ),
              ),
              TextFormField(
                key: widget.fieldKey,
                controller: widget.controller,
                focusNode: _focus,
                enabled: widget.enabled,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: widget.autofillHints,
                textInputAction: widget.textInputAction,
                onFieldSubmitted: widget.onFieldSubmitted,
                validator: widget.validator,
                cursorColor: colors.primary,
                style: typography.body.copyWith(
                  color: widget.enabled
                      ? colors.textPrimary
                      : colors.textDisabled,
                ),
                decoration: InputDecoration(
                  filled: false,
                  isDense: true,
                  constraints: const BoxConstraints(),
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  errorStyle: typography.caption.copyWith(color: colors.error),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
