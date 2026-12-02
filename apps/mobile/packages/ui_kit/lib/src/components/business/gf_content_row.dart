import '../atoms/gf_decorated_name.dart';
import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../atoms/gf_avatar.dart';
import '../gf_media_image.dart';
import '../gf_symbol.dart';

/// A flat preview with one compact identity/action line and an aligned body.
/// When [contextLabel] is present, [author] identifies the activity actor;
/// otherwise it identifies the content author. Missing authors stay anonymous.
class GfContentRow extends StatelessWidget {
  const GfContentRow({
    super.key,
    required this.author,
    required this.avatarUrl,
    this.avatarFrameColors = const [],
    this.avatarFrameAssetUrl = '',
    this.avatarFrameScale = 1.25,
    this.nicknameColors = const [],
    required this.time,
    required this.text,
    this.title = '',
    this.contextLabel = '',
    this.contextSymbol,
    this.thumbnailUrl = '',
    this.onTap,
    this.onAuthorTap,
    this.footer,
  });
  final String author, avatarUrl, time, text, title, contextLabel, thumbnailUrl;
  final List<Color> avatarFrameColors, nicknameColors;
  final Widget? footer;
  final String? contextSymbol;
  final VoidCallback? onTap, onAuthorTap;

  final String avatarFrameAssetUrl;
  final double avatarFrameScale;
  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final muted = TextStyle(
      fontSize: 12.5,
      height: 1.35,
      color: colors.textSecondary,
    );
    return Material(
      color: colors.canvas,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(14, 10, 14, footer == null ? 10 : 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    button: onAuthorTap != null,
                    label: onAuthorTap == null ? null : author,
                    child: InkWell(
                      onTap: onAuthorTap,
                      customBorder: const CircleBorder(),
                      child: SizedBox.square(
                        dimension: 44,
                        child: Center(
                          child: GfAvatar(
                            frameColors: avatarFrameColors,
                            frameAssetUrl: avatarFrameAssetUrl,
                            frameScale: avatarFrameScale,
                            src: avatarUrl,
                            size: 38,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (author.isNotEmpty)
                                GfDecoratedName(
                                  author,
                                  colors: nicknameColors,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    height: 1.35,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              if (contextLabel.isNotEmpty)
                                GfText.rich(
                                  TextSpan(
                                    children: [
                                      if (contextSymbol != null)
                                        WidgetSpan(
                                          alignment:
                                              PlaceholderAlignment.middle,
                                          child: Padding(
                                            padding:
                                                const EdgeInsetsDirectional.only(
                                                  end: 4,
                                                ),
                                            child: GfSymbol(
                                              contextSymbol!,
                                              size: 13,
                                              color: colors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      TextSpan(text: contextLabel),
                                    ],
                                  ),
                                  style: muted,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              if (time.isNotEmpty) GfText(time, style: muted),
                            ],
                          ),
                        ),
                        if (title.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: GfText(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.15,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        if (text.isNotEmpty || thumbnailUrl.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: GfText(
                                    text,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.42,
                                      color: title.isEmpty
                                          ? colors.textPrimary
                                          : colors.textSecondary,
                                    ),
                                  ),
                                ),
                                if (thumbnailUrl.isNotEmpty) ...[
                                  const SizedBox(width: 10),
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        GfRadius.sm,
                                      ),
                                      border: Border.all(
                                        color: colors.mediaBorder,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        GfRadius.sm,
                                      ),
                                      child: GfNetworkImage(
                                        thumbnailUrl,
                                        width: 60,
                                        height: 60,
                                        fit: BoxFit.cover,
                                        excludeFromSemantics: true,
                                        cacheWidth:
                                            (60 *
                                                    MediaQuery.devicePixelRatioOf(
                                                      context,
                                                    ))
                                                .round(),
                                        errorBuilder: (_, _, _) =>
                                            const SizedBox.shrink(),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        if (footer != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: footer!,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: gfHairline(context),
              child: ColoredBox(color: colors.separator),
            ),
          ],
        ),
      ),
    );
  }
}
