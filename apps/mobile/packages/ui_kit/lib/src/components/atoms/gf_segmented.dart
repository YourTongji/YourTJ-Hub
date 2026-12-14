import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_motion.dart';

const _padding = EdgeInsets.symmetric(
  horizontal: GfSpace.md,
  vertical: GfSpace.sm,
);

/// Quiet segmented choice with native focus, selected semantics and a minimum
/// 48-pixel target. Labels may wrap as the system text size grows.
class GfSegmented<T> extends StatelessWidget {
  const GfSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelected,
    this.expanded = true,
    this.fitLabelPair = false,
  });

  /// (label, value) pairs rendered left to right.
  final List<(String, T)> segments;

  final T selected;
  final ValueChanged<T> onSelected;

  /// Whether the control stretches to fill available width (web
  /// `inline-grid`; mobile keeps it full-width by default).
  final bool expanded;

  /// For an expanded pair, redistribute spare width only if this keeps
  /// both labels on one line. Otherwise the two segments stay equal.
  final bool fitLabelPair;

  double _leadingWidth(BuildContext context, double width) {
    // Measure the selected weight on both sides to keep the targets still
    // when selection changes. Preserve the full text scale and hit areas.
    final style = GfTheme.typographyOf(context).subhead.copyWith(
      fontWeight: MediaQuery.boldTextOf(context)
          ? FontWeight.bold
          : FontWeight.w600,
    );
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    double requiredWidth(String label) {
      painter.text = TextSpan(text: label, style: style);
      painter.layout();
      return math.max(
        GfControl.large,
        painter.width.ceilToDouble() + _padding.horizontal,
      );
    }

    final leading = requiredWidth(segments.first.$1);
    final trailing = requiredWidth(segments.last.$1);
    painter.dispose();
    final half = width / 2;
    return leading + trailing <= width
        ? half.clamp(leading, width - trailing)
        : half;
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceTonal,
        borderRadius: BorderRadius.circular(GfRadius.full),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stretch = expanded && constraints.hasBoundedWidth;
          Widget item((String, T) segment) => _SegmentedItem<T>(
            label: segment.$1,
            selected: segment.$2 == selected,
            onTap: () => onSelected(segment.$2),
          );
          if (stretch && fitLabelPair && segments.length == 2) {
            return Row(
              children: [
                SizedBox(
                  width: _leadingWidth(context, constraints.maxWidth),
                  child: item(segments.first),
                ),
                Expanded(child: item(segments.last)),
              ],
            );
          }
          return Row(
            mainAxisSize: stretch ? MainAxisSize.max : MainAxisSize.min,
            children: [
              for (final segment in segments)
                Flexible(
                  fit: stretch ? FlexFit.tight : FlexFit.loose,
                  child: item(segment),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SegmentedItem<T> extends StatelessWidget {
  const _SegmentedItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);

    final GfTypography typography = GfTheme.typographyOf(context);
    final Duration duration = GfMotion.duration(context, GfMotion.selection);

    return MergeSemantics(
      child: Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: duration,
          curve: GfMotion.enterCurve,
          decoration: BoxDecoration(
            color: selected ? gfSegmentThumbColor(colors) : Colors.transparent,
            borderRadius: BorderRadius.circular(GfRadius.full),
            boxShadow: selected
                ? colors.elevation(GfElevation.low)
                : const <BoxShadow>[],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              customBorder: const StadiumBorder(),
              child: Container(
                constraints: const BoxConstraints(minHeight: GfControl.large),
                padding: _padding,
                child: Align(
                  alignment: Alignment.center,
                  widthFactor: 1,
                  child: AnimatedDefaultTextStyle(
                    duration: duration,
                    style: typography.subhead.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected
                          ? colors.textPrimary
                          : colors.textSecondary,
                    ),
                    child: GfText(label, textAlign: TextAlign.center),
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

/// Selected thumb colour shared by [GfSegmented] and `GfPillSwitch`.
Color gfSegmentThumbColor(GfColors colors) =>
    colors.isDark ? colors.surfaceTonalStrong : colors.base100;
