import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';

/// Single selection within one term/grade; typing never changes the plan.
class ScheduleMajorPicker extends StatefulWidget {
  const ScheduleMajorPicker({
    super.key,
    required this.items,
    required this.selectedCode,
    required this.contextLabel,
  });
  final List<PkMajor> items;
  final String? selectedCode;
  final String contextLabel;
  @override
  State<ScheduleMajorPicker> createState() => _ScheduleMajorPickerState();
}

class _ScheduleMajorPickerState extends State<ScheduleMajorPicker> {
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() => setState(_search.clear);

  String _displayName(PkMajor item) {
    // PK may encode a display label as year(code name). Strip only that
    // recognized wrapper with the same code; retain nested name parentheses.
    final match = RegExp(r'^\d{4}\((\S+)\s+(.+)\)$').firstMatch(item.name);
    return match != null && match.group(1) == item.code
        ? match.group(2)!
        : item.name;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final query = _search.text.trim().toLowerCase();
    final items = widget.items
        .where(
          (item) =>
              _displayName(item).toLowerCase().contains(query) ||
              item.code.toLowerCase().contains(query),
        )
        .toList();
    final filters = SingleChildScrollView(
      primary: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GfSheetHeader(
            title: l.scheduleMajor,
            description: widget.contextLabel,
            closeLabel: l.commonClose,
            onClose: () => Navigator.pop(context),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GfSearchField(
              key: const Key('schedule-major-search'),
              controller: _search,
              hintText: l.scheduleMajorSearchHint,
              clearLabel: l.courseCopyClearSearch,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );

    final results = items.isEmpty
        ? null
        : ListView.separated(
            shrinkWrap: true,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: items.length,
            separatorBuilder: (_, _) =>
                GfDivider(inset: 16, color: colors.separator),
            itemBuilder: (context, index) {
              final item = items[index];
              final selected = item.code == widget.selectedCode;
              return Semantics(
                selected: selected,
                child: GfSettingRow(
                  key: ValueKey('schedule-major-option-${item.code}'),
                  title: _displayName(item),
                  description: item.code,
                  trailing: selected
                      ? GfSymbol('check', size: 18, color: colors.primary)
                      : const SizedBox.shrink(),
                  onTap: () => Navigator.pop(context, item),
                ),
              );
            },
          );

    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Keep the field mounted when the keyboard changes the axis.
          // Below this height, a header and search can hide the first result.
          final beside =
              constraints.maxWidth >= 480 && constraints.maxHeight < 240;
          return Flex(
            direction: beside ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                flex: beside ? 1 : 0,
                fit: FlexFit.tight,
                child: filters,
              ),
              Flexible(
                fit: beside ? FlexFit.tight : FlexFit.loose,
                child:
                    results ??
                    _empty(
                      context,
                      compact: beside,
                      filtering: query.isNotEmpty,
                    ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _empty(
    BuildContext context, {
    required bool compact,
    required bool filtering,
  }) {
    final l = AppLocalizations.of(context);
    final message = filtering ? l.scheduleMajorNoMatch : l.courseCopyNoOptions;
    final clear = filtering
        ? GfButton(
            label: l.courseCopyClearSearch,
            variant: GfButtonVariant.ghost,
            size: GfButtonSize.small,
            onPressed: _clear,
          )
        : null;
    if (!compact) return GfEmpty(message: message, action: clear);
    return Center(
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GfText(message, textAlign: TextAlign.center),
            ?clear,
          ],
        ),
      ),
    );
  }
}
