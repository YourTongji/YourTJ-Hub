import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../server_messages.dart';
import '../../widgets/confirm_discard_edit.dart';
import '../../widgets/user_badge.dart';

/// One ordered list owns both inclusion and display order. Disabled badges stay
/// available below the selected badges; saving an empty list is intentional.
class BadgeDisplayDialog extends StatefulWidget {
  const BadgeDisplayDialog({
    super.key,
    required this.badges,
    required this.selected,
    required this.onSave,
    this.wearableBadges = const [],
    this.wornBadgeCode = '',
    this.onWear,
    this.onClose,
  });
  final List<UserBadgePayload> badges;
  final List<UserBadgePayload> selected;
  final Future<void> Function(List<String>) onSave;
  final List<UserBadgePayload> wearableBadges;
  final String wornBadgeCode;
  final Future<void> Function(String)? onWear;
  final ValueChanged<bool>? onClose;

  @override
  State<BadgeDisplayDialog> createState() => _BadgeDisplayDialogState();
}

class _BadgeDisplayDialogState extends State<BadgeDisplayDialog> {
  late final List<String> _initial = widget.selected
      .map((b) => b.code)
      .where((code) => widget.badges.any((b) => b.code == code))
      .toSet()
      .take(5)
      .toList();
  late final List<String> _codes = List.of(_initial);
  late String _worn = widget.wornBadgeCode;
  late String _savedWorn = widget.wornBadgeCode;
  bool _wearAcknowledged = false;
  bool get _dirty => _worn != _savedWorn || !listEquals(_initial, _codes);
  bool _saving = false, _allowPop = false, _closing = false;
  bool _wearExpanded = false, _displayExpanded = false;
  String? _error;
  void _move(int from, int to) {
    if (_saving ||
        from < 0 ||
        from >= _codes.length ||
        to < 0 ||
        to >= _codes.length) {
      return;
    }
    setState(() => _codes.insert(to, _codes.removeAt(from)));
  }

  void _pop(bool saved) {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (widget.onClose != null) {
          widget.onClose!(saved);
        } else {
          Navigator.pop(context, saved);
        }
      }
    });
  }

  Future<void> _close() async {
    if (_saving || _closing) return;
    _closing = true;
    final leave = !_dirty || await confirmDiscardEdit(context);
    _closing = false;
    if (mounted && leave) _pop(false);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_worn != _savedWorn && widget.onWear != null) {
        await widget.onWear!(_worn);
        if (!mounted) return;
        setState(() {
          _savedWorn = _worn;
          _wearAcknowledged = true;
        });
      }
      if (widget.onWear == null || !listEquals(_initial, _codes)) {
        await widget.onSave(List.of(_codes));
      }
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

  Widget _preview(UserBadgePayload badge) => GfBadgeMedallion(
    icon: UserBadgeArtwork.medallion(badge, 40),
    color: userBadgeColor(badge),
    size: 40,
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final ordered = [
      for (final code in _codes)
        widget.badges.firstWhere((b) => b.code == code),
      ...widget.badges.where((b) => !_codes.contains(b.code)),
    ];
    final worn = [
      ...widget.wearableBadges,
      ...widget.badges,
    ].where((b) => b.code == _worn).firstOrNull;
    return PopScope(
      canPop: _allowPop || (!_saving && !_dirty),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: colors.canvasGrouped,
        appBar: GfAppBar(
          title: GfText(l.settingsBadge),
          backgroundColor: colors.canvasGrouped,
          showDivider: false,
          leading: IconButton(
            tooltip: l.commonBack,
            onPressed: _saving ? null : _close,
            icon: const GfSymbol('chevron-left'),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GfButton(
                label: l.commonSave,
                size: GfButtonSize.small,
                loading: _saving,
                onPressed: _save,
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ReorderableListView.builder(
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.fromLTRB(
                  GfSpace.gutter,
                  GfSpace.md,
                  GfSpace.gutter,
                  GfSpace.xxxl,
                ),
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.onWear != null) ...[
                      GfListSection(
                        margin: EdgeInsets.zero,
                        children: [
                          Semantics(
                            expanded: _wearExpanded,
                            child: GfSettingRow(
                              key: const Key('badge-wear-section'),
                              title: l.settingsBadgePick,
                              description: worn?.name ?? l.settingsBadgeNone,
                              leading: worn == null ? null : _preview(worn),
                              trailing: GfSymbol(
                                _wearExpanded ? 'chevron-up' : 'chevron-down',
                                size: GfIconSize.sm,
                                color: colors.textPlaceholder,
                              ),
                              onTap: _saving
                                  ? null
                                  : () => setState(
                                      () => _wearExpanded = !_wearExpanded,
                                    ),
                            ),
                          ),
                          if (_wearExpanded)
                            RadioGroup<String>(
                              groupValue: _worn,
                              onChanged: (value) {
                                if (!_saving && value != null) {
                                  setState(() => _worn = value);
                                }
                              },
                              child: Column(
                                children: [
                                  GfRadioListTile<String>(
                                    value: '',
                                    title: GfText(l.settingsBadgeNone),
                                  ),
                                  for (final badge in widget.wearableBadges)
                                    GfRadioListTile<String>(
                                      value: badge.code,
                                      title: Row(
                                        children: [
                                          _preview(badge),
                                          const SizedBox(width: 10),
                                          Expanded(child: GfText(badge.name)),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: GfSpace.section),
                    ],
                    GfListSection(
                      margin: EdgeInsets.zero,
                      footer: _displayExpanded
                          ? '${l.badgeDisplayHint}\n${l.badgeDisplayReorder}'
                          : null,
                      children: [
                        Semantics(
                          expanded: _displayExpanded,
                          child: GfSettingRow(
                            key: const Key('badge-display-section'),
                            title: l.badgeDisplayTitle,
                            description: l.badgeDisplaySelectedCount(
                              _codes.length,
                            ),
                            trailing: GfSymbol(
                              _displayExpanded ? 'chevron-up' : 'chevron-down',
                              size: GfIconSize.sm,
                              color: colors.textPlaceholder,
                            ),
                            onTap: _saving
                                ? null
                                : () => setState(
                                    () => _displayExpanded = !_displayExpanded,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    if (_displayExpanded) const SizedBox(height: GfSpace.md),
                    if (_wearAcknowledged && _error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: GfSpace.md),
                        child: GfText(
                          l.settingsProfilePartialSave(l.settingsBadge),
                          style: GfTheme.typographyOf(
                            context,
                          ).caption.copyWith(color: colors.textSecondary),
                        ),
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: GfSpace.md),
                        child: Semantics(
                          liveRegion: true,
                          child: GfStatusMessage(message: _error!),
                        ),
                      ),
                  ],
                ),
                itemCount: _displayExpanded ? ordered.length : 0,
                onReorderItem: (from, to) {
                  if (_codes.isNotEmpty) {
                    _move(from, to.clamp(0, _codes.length - 1));
                  }
                },
                itemBuilder: (context, index) {
                  final badge = ordered[index];
                  final selected = _codes.contains(badge.code);
                  final canToggle = !_saving && (selected || _codes.length < 5);
                  void toggle(bool? checked) => setState(() {
                    if (checked == true) {
                      _codes.add(badge.code);
                    } else {
                      _codes.remove(badge.code);
                    }
                  });
                  return Material(
                    key: ValueKey('badge-row-${badge.code}'),
                    color: colors.surfaceGrouped,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: index == 0
                            ? const Radius.circular(GfRadius.lg)
                            : Radius.zero,
                        bottom: index == ordered.length - 1
                            ? const Radius.circular(GfRadius.lg)
                            : Radius.zero,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DecoratedBox(
                      decoration: index > 0
                          ? BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: colors.separator,
                                  width: gfHairline(context),
                                ),
                              ),
                            )
                          : const BoxDecoration(),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                      child: Row(
                        children: [
                          Expanded(
                            child: MergeSemantics(
                              child: InkWell(
                                onTap: canToggle
                                    ? () => toggle(!selected)
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Checkbox(
                                        key: Key('badge-select-${badge.code}'),
                                        value: selected,
                                        onChanged: canToggle ? toggle : null,
                                      ),
                                      GfBadgeMedallion(
                                        icon: UserBadgeArtwork.medallion(
                                          badge,
                                          40,
                                        ),
                                        color: userBadgeColor(badge),
                                        size: 40,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: GfText(
                                          badge.name,
                                          style: GfTheme.typographyOf(
                                            context,
                                          ).bodyStrong,
                                        ),
                                      ),
                                      if (selected)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          child: GfText(
                                            '${index + 1}',
                                            key: ValueKey(
                                              'badge-position-${badge.code}',
                                            ),
                                            style: GfTheme.typographyOf(context)
                                                .caption
                                                .copyWith(
                                                  color: colors.iconMuted,
                                                ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (selected)
                            ReorderableDragStartListener(
                              index: index,
                              enabled: !_saving,
                              child: Semantics(
                                label: l.badgeDisplayReorder,
                                value: '${index + 1}',
                                increasedValue: '${index + 2}',
                                decreasedValue: '$index',
                                onIncrease:
                                    _saving || index == _codes.length - 1
                                    ? null
                                    : () => _move(index, index + 1),
                                onDecrease: _saving || index == 0
                                    ? null
                                    : () => _move(index, index - 1),
                                child: Tooltip(
                                  message: l.badgeDisplayReorder,
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: ColoredBox(
                                      color: Colors.transparent,
                                      child: Center(
                                        child: GfSymbol(
                                          'grip-vertical',
                                          size: 20,
                                          color: colors.iconMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 48),
                        ],
                      ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
