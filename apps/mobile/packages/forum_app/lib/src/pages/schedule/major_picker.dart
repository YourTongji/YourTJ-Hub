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
    return SafeArea(
      top: false,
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
          Flexible(
            child: items.isEmpty
                ? GfEmpty(
                    message: query.isEmpty
                        ? l.courseCopyNoOptions
                        : l.scheduleMajorNoMatch,
                    action: query.isEmpty
                        ? null
                        : GfButton(
                            label: l.courseCopyClearSearch,
                            variant: GfButtonVariant.ghost,
                            size: GfButtonSize.small,
                            onPressed: _clear,
                          ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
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
                              ? GfSymbol(
                                  'check',
                                  size: 18,
                                  color: colors.primary,
                                )
                              : const SizedBox.shrink(),
                          onTap: () => Navigator.pop(context, item),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
