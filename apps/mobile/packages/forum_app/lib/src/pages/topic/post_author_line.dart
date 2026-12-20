import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import 'post_solution_check.dart';

/// One inline author tag (OP, anonymous persona, ...) shown beside a name.
class PostAuthorTag {
  const PostAuthorTag({
    required this.label,
    required this.style,
    required this.backgroundColor,
    this.horizontalPadding = 5,
    this.verticalPadding = 1.5,
    this.borderRadius,
  });

  final String label;
  final TextStyle style;
  final Color backgroundColor;
  final double horizontalPadding;
  final double verticalPadding;
  final BorderRadius? borderRadius;
}

/// Single-line author header shared by flat posts and tree comments.
///
/// The name shrinks with an ellipsis; tags, the solution stamp and the floor
/// number keep their natural width while there is room, and are dropped instead
/// of overflowing or leaving an empty pill at extreme widths / text scales.
class PostAuthorLine extends StatelessWidget {
  const PostAuthorLine({
    super.key,
    required this.name,
    required this.tags,
    required this.showStamp,
    required this.stampLabel,
    this.stampKey,
    required this.postNo,
    required this.postNoStyle,
  });

  final Widget name;
  final List<PostAuthorTag> tags;
  final bool showStamp;
  final String stampLabel;
  final Key? stampKey;
  final int postNo;
  final TextStyle postNoStyle;

  static const double _minNameWidth = 44;
  static const TextStyle _stampMeasureStyle = TextStyle(
    fontSize: 10.5,
    height: 1.15,
    fontWeight: FontWeight.w900,
    letterSpacing: 1.5,
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final TextScaler scaler = MediaQuery.textScalerOf(context);
        double measure(String text, TextStyle style) {
          final TextPainter painter = TextPainter(
            text: TextSpan(text: text, style: style),
            maxLines: 1,
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout();
          return painter.width;
        }

        final double available = constraints.maxWidth;
        final double noWidth = postNo > 0
            ? measure('#$postNo', postNoStyle) + 6
            : 0;
        final bool showNo =
            postNo > 0 && available - noWidth >= _minNameWidth;
        final double noReserve = showNo ? noWidth : 0;

        double stampReserve = 0;
        bool renderStamp = false;
        if (showStamp) {
          final double stampWidth =
              measure(stampLabel, _stampMeasureStyle) + 13 + 6;
          if (available - noReserve - stampWidth >= _minNameWidth) {
            renderStamp = true;
            stampReserve = stampWidth;
          }
        }

        final double innerWidth = available - noReserve - stampReserve;
        double used = 0;
        final List<Widget> renderedTags = <Widget>[];
        for (final PostAuthorTag tag in tags) {
          final double width =
              measure(tag.label, tag.style) + tag.horizontalPadding * 2 + 6;
          if (innerWidth - used - width < _minNameWidth) continue;
          used += width;
          renderedTags.add(
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: tag.horizontalPadding,
                  vertical: tag.verticalPadding,
                ),
                decoration: BoxDecoration(
                  color: tag.backgroundColor,
                  borderRadius:
                      tag.borderRadius ?? BorderRadius.circular(GfRadius.xs),
                ),
                child: GfText(
                  tag.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tag.style,
                ),
              ),
            ),
          );
        }

        return Row(
          children: <Widget>[
            Expanded(child: name),
            ...renderedTags,
            if (renderStamp)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: PostSolutionStamp(key: stampKey, label: stampLabel),
              ),
            if (showNo)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: GfText('#$postNo', maxLines: 1, style: postNoStyle),
              ),
          ],
        );
      },
    );
  }
}
