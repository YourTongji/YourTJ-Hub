import '../atoms/gf_decorated_name.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layout/gf_adaptive_split_view.dart';
import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../atoms/gf_avatar.dart';
import '../atoms/gf_badge.dart';
import '../atoms/gf_badge_medallion.dart';
import '../gf_horizontal_scroll_view.dart';
import '../gf_media_image.dart';
import '../gf_symbol.dart';

@immutable
class GfUserBadge {
  const GfUserBadge({
    required this.label,
    this.color,
    this.icon,
    this.description = '',
    this.onTap,
  });

  final String label;
  final Color? color;
  final Widget? icon;
  final String description;
  final VoidCallback? onTap;
}

/// Cover, overlapping avatar and actions kept in the same painting boundary.
///
/// A collapsing profile can place this whole header in its flexible space and
/// render the remaining identity details with [GfUserCard.showHeader] disabled.
class GfUserCardHeader extends StatelessWidget {
  const GfUserCardHeader({
    super.key,
    required this.avatarUrl,
    this.avatarFrameColors = const [],
    this.avatarFrameAssetUrl = '',
    this.avatarFrameScale = 1.25,
    this.coverUrl,
    this.avatarBadge,
    this.actions,
    this.coverHeight,
    this.actionHeight,
  });

  /// Profile avatar visual diameter and canvas cutout ring.
  static const double avatarSize = 76;
  static const double avatarRing = 3;
  static const double avatarOverlap = avatarSize / 2 + avatarRing; // 41px

  /// Leaves 13px below the avatar's 41px overlap and 4px below a 48px touch
  /// target before identity content starts.
  static const double minimumActionHeight = 54;

  /// Keep the avatar clear while preserving the action's full touch target.
  static const EdgeInsets actionPadding = EdgeInsets.fromLTRB(112, 2, 16, 4);

  /// Reserves room for a two-line action label at larger text sizes.
  static double actionHeightFor(TextScaler textScaler) => math.max(
    minimumActionHeight,
    textScaler.scale(14) * 2 * 1.4 + 16 + actionPadding.vertical,
  );

  final String avatarUrl;
  final List<Color> avatarFrameColors;
  final String avatarFrameAssetUrl;
  final double avatarFrameScale;
  final String? coverUrl;
  final Widget? avatarBadge;
  final Widget? actions;
  final double? coverHeight;

  /// A fixed action band for a sliver whose expanded extent is known upfront.
  /// Without it, the band grows naturally while retaining the avatar clearance.
  final double? actionHeight;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final actionBand = Padding(
      padding: actionPadding,
      child: Align(
        alignment: Alignment.topRight,
        heightFactor: 1,
        child: actions,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final coverHeight =
            this.coverHeight ?? GfUserCard.coverHeightFor(constraints.maxWidth);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  key: const Key('profile-cover-image'),
                  width: double.infinity,
                  height: coverHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceTonal,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          Color.alphaBlend(
                            colors.primarySoft,
                            colors.surfaceTonal,
                          ),
                          colors.surfaceTonal,
                        ],
                      ),
                    ),
                    child: coverUrl?.isNotEmpty == true
                        ? GfNetworkImage(
                            coverUrl!,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                            cacheWidth:
                                (constraints.maxWidth *
                                        MediaQuery.devicePixelRatioOf(context))
                                    .round(),
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          )
                        : null,
                  ),
                ),
                if (actionHeight case final height?)
                  SizedBox(height: height, child: actionBand)
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: minimumActionHeight,
                    ),
                    child: actionBand,
                  ),
              ],
            ),
            Positioned(
              left: 16,
              top: coverHeight - avatarOverlap,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.canvas,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(avatarRing),
                  child: GfAvatar(
                    frameColors: avatarFrameColors,
                    frameAssetUrl: avatarFrameAssetUrl,
                    frameScale: avatarFrameScale,
                    src: avatarUrl,
                    size: avatarSize,
                    badge: avatarBadge,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Social profile header: cover and overlapping avatar, trailing actions,
/// identity, public details and compact inline statistics.
class GfUserCard extends StatelessWidget {
  static const double badgeMedallionSize = 34;

  const GfUserCard({
    super.key,
    required this.avatarUrl,
    this.avatarFrameColors = const [],
    this.avatarFrameAssetUrl = '',
    this.avatarFrameScale = 1.25,
    required this.name,
    this.nicknameColors = const [],
    required this.username,
    this.showUsername = true,
    this.nameBadges = const <Widget>[],
    this.usernameAction,
    this.bio,
    this.signature,
    this.coverUrl,
    this.badges = const <String>[],
    this.coloredBadges = const <GfUserBadge>[],
    this.stats = const <(String, String)>[],
    this.statActions = const {},
    this.actions,
    this.details,
    this.detailsLabel,
    this.avatarBadge,
    this.showHeader = true,
    this.coverHeight,
    this.compact = false,
  });

  static bool usesShortHeader(Size window) =>
      window.width >= 520 && window.height > 0 && window.height < 500;

  /// In short windows leave room for the 56-point navigation bar and
  /// avatar overlap, then give the remaining space to the profile tabs.
  static double coverHeightFor(
    double width, {
    double topInset = 0,
    double viewportHeight = double.infinity,
  }) => usesShortHeader(Size(width, viewportHeight))
      ? topInset + kToolbarHeight + GfUserCardHeader.avatarOverlap + GfSpace.xs
      : math.max((width / 3).clamp(112.0, 168.0), topInset + 92);

  final String avatarUrl;
  final List<Color> avatarFrameColors;
  final String avatarFrameAssetUrl;
  final double avatarFrameScale;
  final String name;
  final List<Color> nicknameColors;
  final String username;
  final bool showUsername;
  final List<Widget> nameBadges;

  /// Compact action kept beside the handle, away from the name badges.
  final Widget? usernameAction;
  final String? bio;
  final String? signature;
  final String? coverUrl;

  /// Omit the complete cover/avatar/action block when it is rendered elsewhere.
  final bool showHeader;
  final double? coverHeight;

  /// Tightens text grouping for bounded profile previews without changing the
  /// public profile header's established rhythm.
  final bool compact;

  /// Supplemental badge labels below public details (e.g. Admin, online).
  final List<String> badges;

  /// Icon-only badges with source-defined artwork, color and optional details.
  final List<GfUserBadge> coloredBadges;

  /// (label, value) pairs kept in one adaptive statistics row.
  final List<(String, String)> stats;

  /// Optional navigation actions keyed by the zero-based statistic index.
  /// Actionable statistics have a full-width, keyboard-accessible 48px target.
  final Map<int, VoidCallback> statActions;

  /// Optional action buttons row (e.g. follow / message / edit).
  final Widget? actions;

  /// Public metadata such as website and social links, below the bio.
  final Widget? details;

  /// Enables a disclosure for optional details in a short member profile.
  /// Persona hints and preview cards stay in the normal flow.
  final String? detailsLabel;

  /// The selected, worn badge attached to the profile avatar.
  final Widget? avatarBadge;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final sectionGap = compact ? 6.0 : 8.0;
    final nameText = GfDecoratedName(
      name,
      colors: nicknameColors,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 21,
        height: 1.24,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: colors.textPrimary,
      ),
    );
    final nameRow = compact
        ? Row(
            key: const ValueKey('profile-name-row'),
            children: [
              Expanded(child: nameText),
              for (final badge in nameBadges) ...[
                const SizedBox(width: 6),
                badge,
              ],
            ],
          )
        : Wrap(
            key: const ValueKey('profile-name-row'),
            spacing: compact ? 6 : 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [nameText, ...nameBadges],
          );
    final usernameText = GfText(
      '@$username',
      maxLines: compact ? 1 : null,
      overflow: compact ? TextOverflow.ellipsis : null,
      style: TextStyle(fontSize: 14, height: 1.35, color: colors.textSecondary),
    );
    final usernameRow = compact || usernameAction != null
        ? Row(
            children: [
              Expanded(child: usernameText),
              ?usernameAction,
            ],
          )
        : usernameText;
    final profileBadges = <Widget>[
      for (final badge in badges)
        GfBadge(label: badge, variant: GfBadgeVariant.info),
      for (final badge in coloredBadges)
        MergeSemantics(
          child: Semantics(
            label: badge.label,
            button: badge.onTap != null,
            child: Tooltip(
              message: [
                badge.label,
                badge.description,
              ].where((text) => text.isNotEmpty).join('\n'),
              excludeFromSemantics: true,
              child: TextButton(
                onPressed: badge.onTap,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  maximumSize: const Size(44, 44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const CircleBorder(),
                ),
                child: Align(
                  // Balance visible gaps around the taller stat target.
                  alignment: Alignment.bottomCenter,
                  child: ExcludeSemantics(
                    child: GfBadgeMedallion(
                      size: badgeMedallionSize,
                      color: badge.color ?? colors.primary,
                      icon: badge.icon ?? const GfSymbol('award', size: 22),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ];

    final inlineStats =
        !compact &&
        !showHeader &&
        stats.isNotEmpty &&
        usesShortHeader(MediaQuery.sizeOf(context)) &&
        GfAdaptiveSplitPaneScope.maybeOf(context)?.isSplit != true;
    final extra = <Widget>[
      if (bio != null && bio!.trim().isNotEmpty) ...<Widget>[
        SizedBox(height: sectionGap),
        GfText(
          bio!.trim(),
          style: TextStyle(
            fontSize: 15,
            height: 1.4,
            color: colors.textPrimary,
          ),
        ),
      ],
      if (signature?.trim().isNotEmpty == true) ...[
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Transform.flip(
                flipX: true,
                child: GfSymbol(
                  'feather',
                  size: 13,
                  color: colors.textSecondary.withValues(alpha: .72),
                ),
              ),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: GfText(
                signature!.trim(),
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
      if (details != null) ...<Widget>[SizedBox(height: sectionGap), details!],
      if (badges.isNotEmpty || coloredBadges.isNotEmpty) ...[
        const SizedBox(height: 3),
        SizedBox(
          key: const ValueKey('profile-badges-row'),
          width: double.infinity,
          child: compact
              ? GfHorizontalScrollView(
                  scrollViewKey: const ValueKey('profile-badges-scroll'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < profileBadges.length; i++) ...[
                        if (i > 0) const SizedBox(width: 2),
                        profileBadges[i],
                      ],
                    ],
                  ),
                )
              : Wrap(
                  alignment: WrapAlignment.start,
                  spacing: 2,
                  runSpacing: 4,
                  children: profileBadges,
                ),
        ),
      ],
    ];
    final identity = [
      nameRow,
      const SizedBox(height: 2),
      if (showUsername) usernameRow,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (showHeader)
          GfUserCardHeader(
            avatarFrameColors: avatarFrameColors,
            avatarFrameAssetUrl: avatarFrameAssetUrl,
            avatarFrameScale: avatarFrameScale,
            avatarUrl: avatarUrl,
            coverUrl: coverUrl,
            avatarBadge: avatarBadge,
            actions: actions,
            coverHeight: coverHeight,
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, showHeader ? 12 : 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (inlineStats)
                SizedBox(
                  width: double.infinity,
                  // Keep full-size controls. Long names, translations and
                  // enlarged text can put the counts back on their own line.
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: GfSpace.lg,
                    runSpacing: GfSpace.xs,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: identity,
                      ),
                      _statistics(colors),
                    ],
                  ),
                )
              else
                ...identity,
              if (inlineStats && detailsLabel != null && extra.isNotEmpty)
                _ProfileDetails(
                  label: detailsLabel!,
                  summary: bio?.trim() ?? '',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: extra,
                  ),
                )
              else
                ...extra,
              if (!inlineStats && stats.isNotEmpty) ...<Widget>[
                const SizedBox(height: 3),
                _statistics(colors),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _statistics(GfColors colors) => GfHorizontalScrollView(
    scrollViewKey: const ValueKey('profile-stats-row'),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < stats.length; i++) ...[
          if (i > 0) SizedBox(width: compact ? 10 : 14),
          ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: statActions[i] == null ? 0 : 48,
            ),
            child: MergeSemantics(
              child: Semantics(
                button: statActions[i] != null,
                child: InkWell(
                  onTap: statActions[i],
                  borderRadius: BorderRadius.circular(GfRadius.sm),
                  child: SizedBox(
                    height: statActions[i] == null ? 44 : 48,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GfText(
                            stats[i].$2,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 3),
                          GfText(
                            stats[i].$1,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 14,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// Keep navigation visible by default. Expansion is local to this profile
/// and adds the full content to the existing page scroll view.
class _ProfileDetails extends StatefulWidget {
  const _ProfileDetails({
    required this.label,
    required this.summary,
    required this.child,
  });

  final String label;
  final String summary;
  final Widget child;

  @override
  State<_ProfileDetails> createState() => _ProfileDetailsState();
}

class _ProfileDetailsState extends State<_ProfileDetails> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        button: true,
        expanded: _expanded,
        child: InkWell(
          key: const Key('profile-detail-toggle'),
          borderRadius: BorderRadius.circular(GfRadius.sm),
          onTap: () => setState(() => _expanded = !_expanded),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: GfControl.touch),
            child: Row(
              children: [
                Expanded(
                  child: GfText(
                    _expanded || widget.summary.isEmpty
                        ? widget.label
                        : widget.summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GfTheme.typographyOf(context).subhead,
                  ),
                ),
                const SizedBox(width: GfSpace.sm),
                GfSymbol(_expanded ? 'chevron-up' : 'chevron-down', size: 18),
              ],
            ),
          ),
        ),
      ),
      if (_expanded) widget.child,
    ],
  );
}
