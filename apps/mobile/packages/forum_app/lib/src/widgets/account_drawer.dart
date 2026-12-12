import 'user_decoration.dart';
import 'stickers/sticker_strings.dart';
import 'package:core/core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../l10n/app_localizations.dart';
import '../asset_url.dart';
import '../current_user.dart';
import '../format.dart';
import '../navigation/tab_swipe_surface.dart';
import '../providers.dart';
import '../theme_mode.dart';

final accountDrawerLayerKey = GlobalKey<AccountDrawerLayerState>();

class AccountDrawerLayer extends StatefulWidget {
  const AccountDrawerLayer({
    super.key,
    required this.child,
    required this.onChanged,
  });

  final Widget child;
  final ValueChanged<bool> onChanged;

  @override
  State<AccountDrawerLayer> createState() => AccountDrawerLayerState();
}

class AccountDrawerLayerState extends State<AccountDrawerLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: GfMotion.overlay,
  )..addListener(_onProgress);
  final FocusScopeNode _focusScopeNode = FocusScopeNode();
  final DrawerGesturePolicy _drawerGesturePolicy = DrawerGesturePolicy();
  LocalHistoryEntry? _historyEntry;
  double _drawerWidth = 0;
  double _openingWidth = 0;
  int _direction = 1;
  bool _reportedOpen = false;
  bool _disposing = false;
  bool _dragActive = false;

  void _onProgress() {
    final open = _progress.value >= .5;
    if (open != _reportedOpen) {
      _reportedOpen = open;
      widget.onChanged(open);
    }
    setState(() {});
  }

  void open() {
    _ensureHistoryEntry();
    _progress.animateTo(
      1,
      duration: GfMotion.duration(context, GfMotion.overlay),
      curve: GfMotion.enterCurve,
    );
  }

  void close() {
    final entry = _historyEntry;
    if (entry == null) {
      _animateClosed();
      return;
    }
    _historyEntry = null;
    entry.remove();
  }

  void _animateClosed() {
    _progress.animateTo(
      0,
      duration: GfMotion.duration(context, GfMotion.overlay),
      curve: GfMotion.layoutCurve,
    );
  }

  void _ensureHistoryEntry() {
    if (_historyEntry != null) return;
    final route = ModalRoute.of(context);
    if (route == null) return;
    late final LocalHistoryEntry entry;
    entry = LocalHistoryEntry(
      onRemove: () {
        if (identical(_historyEntry, entry)) _historyEntry = null;
        if (!_disposing && mounted && _progress.value > 0) _animateClosed();
      },
      impliesAppBarDismissal: false,
    );
    _historyEntry = entry;
    route.addLocalHistoryEntry(entry);
    FocusScope.of(context).setFirstFocus(_focusScopeNode);
  }

  void _startDrag(DragStartDetails _) {
    _progress.stop();
    _dragActive = true;
    if (_progress.value == 0) _ensureHistoryEntry();
  }

  void _updateDrag(DragUpdateDetails details) {
    if (_drawerWidth == 0) return;
    _progress.value =
        (_progress.value +
                (details.primaryDelta ?? 0) * _direction / _drawerWidth)
            .clamp(0, 1);
  }

  void _endDrag(DragEndDetails details) {
    _dragActive = false;
    final velocity = details.velocity.pixelsPerSecond.dx * _direction;
    if (velocity.abs() >= 365) {
      if (velocity > 0) {
        open();
      } else {
        close();
      }
    } else if (_progress.value >= .5) {
      open();
    } else {
      close();
    }
  }

  void _cancelDrag() {
    if (!_dragActive) return;
    _dragActive = false;
    if (_progress.value >= .5) {
      open();
    } else {
      close();
    }
  }

  @override
  void dispose() {
    _disposing = true;
    final entry = _historyEntry;
    _historyEntry = null;
    entry?.remove();
    _progress
      ..removeListener(_onProgress)
      ..dispose();
    _focusScopeNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Advertise the open overlay before Android starts a predictive back.
    canPop: _historyEntry == null,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop || _historyEntry == null) return;
      close();
    },
    child: LayoutBuilder(
      builder: (context, constraints) {
        _drawerWidth = (constraints.maxWidth * .84).clamp(0, 400);
        _openingWidth = constraints.maxWidth * drawerSwipeOpeningFraction;
        _direction = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
        return RawGestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          gestures: {
            _DirectionalDrawerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  _DirectionalDrawerGestureRecognizer
                >(
                  _DirectionalDrawerGestureRecognizer.new,
                  (recognizer) => recognizer
                    ..screenWidth = constraints.maxWidth
                    ..drawerWidth = _drawerWidth
                    ..openingWidth = _openingWidth
                    ..openingDirection = _direction
                    ..isOpen = (() => _progress.value > 0)
                    ..canOpen = _drawerGesturePolicy.canOpen
                    ..dragStartBehavior = DragStartBehavior.down
                    ..onStart = _startDrag
                    ..onUpdate = _updateDrag
                    ..onEnd = _endDrag
                    ..onCancel = _cancelDrag,
                ),
          },
          child: DrawerGestureGate(
            policy: _drawerGesturePolicy,
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.hardEdge,
              children: [
                IgnorePointer(
                  ignoring: _progress.value > 0,
                  child: ExcludeSemantics(
                    excluding: _progress.value > 0,
                    child: widget.child,
                  ),
                ),
                if (_progress.value > 0) ...[
                  Positioned.fill(
                    child: BlockSemantics(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: close,
                        child: Semantics(
                          label: MaterialLocalizations.of(
                            context,
                          ).modalBarrierDismissLabel,
                          child: ColoredBox(
                            color: Colors.black.withValues(
                              alpha: .54 * _progress.value,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: 0,
                    bottom: 0,
                    start: -_drawerWidth * (1 - _progress.value),
                    width: _drawerWidth,
                    child: FocusScope(
                      node: _focusScopeNode,
                      child: MediaQuery.removePadding(
                        context: context,
                        // A floating leading drawer never reaches the far
                        // side of a wide window, even when the rail moves.
                        removeRight:
                            _direction > 0 &&
                            constraints.maxWidth - _drawerWidth >=
                                MediaQuery.paddingOf(context).right,
                        removeLeft:
                            _direction < 0 &&
                            constraints.maxWidth - _drawerWidth >=
                                MediaQuery.paddingOf(context).left,
                        child: const AccountDrawer(),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _DirectionalDrawerGestureRecognizer
    extends HorizontalDragGestureRecognizer {
  _DirectionalDrawerGestureRecognizer()
    : super(supportedDevices: const {PointerDeviceKind.touch}) {
    onlyAcceptDragOnThreshold = true;
  }

  double screenWidth = 0;
  double drawerWidth = 0;
  double openingWidth = 0;
  int openingDirection = 1;
  bool Function() isOpen = () => false;
  bool Function(int) canOpen = (_) => true;
  final Map<int, Offset> _origins = {};
  final Map<int, int> _directions = {};
  final Set<int> _acceptedPointers = {};

  @override
  bool isPointerAllowed(PointerEvent event) {
    final x = event.localPosition.dx;
    final open = isOpen();
    final bandWidth = open ? drawerWidth : openingWidth;
    final inLeadingBand = openingDirection > 0
        ? x >= 0 && x <= bandWidth
        : x <= screenWidth && x >= screenWidth - bandWidth;
    return inLeadingBand && super.isPointerAllowed(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _origins[event.pointer] = event.position;
    _directions[event.pointer] = isOpen()
        ? -openingDirection
        : openingDirection;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    final origin = _origins[event.pointer];
    // Arena rejection cannot undo an accepted drag. Keep all subsequent moves
    // flowing, including reversals past the origin and diagonal adjustments.
    if (origin != null &&
        event is PointerMoveEvent &&
        !_acceptedPointers.contains(event.pointer)) {
      if (!isOpen() && !canOpen(event.pointer)) {
        resolve(GestureDisposition.rejected);
        return;
      }
      final delta = event.position - origin;
      final slop = computeHitSlop(event.kind, gestureSettings);
      if (delta.dx * _directions[event.pointer]! < -slop ||
          (delta.dy.abs() >= slop && delta.dy.abs() > delta.dx.abs())) {
        resolve(GestureDisposition.rejected);
        return;
      }
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _origins.remove(event.pointer);
      _directions.remove(event.pointer);
      _acceptedPointers.remove(event.pointer);
    }
    super.handleEvent(event);
  }

  @override
  void acceptGesture(int pointer) {
    _acceptedPointers.add(pointer);
    super.acceptGesture(pointer);
  }

  @override
  void rejectGesture(int pointer) {
    _origins.remove(pointer);
    _directions.remove(pointer);
    _acceptedPointers.remove(pointer);
    super.rejectGesture(pointer);
  }

  @override
  void dispose() {
    _origins.clear();
    _directions.clear();
    _acceptedPointers.clear();
    super.dispose();
  }
}

final accountLayoutProvider = FutureProvider.autoDispose<LayoutPayload>((
  ref,
) async {
  ref.watch(currentUserProvider);
  return (await ref.watch(pageRepositoryProvider).home()).layout;
});

/// Marks the decorative hairline separating the scrollable account entries from
/// the pinned utility footer below.
const Key drawerSectionDividerKey = ValueKey('drawer-section-divider');

/// Key for the theme quick-toggle button in the drawer footer.
const Key drawerThemeToggleKey = ValueKey('drawer-theme-toggle');

// Keyed by the server viewer ID; a session change discards cached identity.
final accountCardProvider = FutureProvider.autoDispose
    .family<UserCardPayload, int>((ref, id) {
      ref.watch(currentUserProvider);
      return ref.watch(userRepositoryProvider).getUserCard(id);
    });

class AccountAvatar extends ConsumerWidget {
  const AccountAvatar({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(accountLayoutProvider);
    final viewer = layout.isLoading ? null : layout.asData?.value.viewer;
    return GfAvatar(
      frameColors: decorationColors(context, viewer?.decoration?.avatarFrame),
      frameAssetUrl: decorationFrameAssetUrl(viewer?.decoration?.avatarFrame),
      frameScale: viewer?.decoration?.avatarFrame?.assetScale ?? 1.25,
      src: resolveApiAssetUrl(viewer?.avatarUrl ?? ''),
      size: 30,
    );
  }
}

class AccountDrawer extends ConsumerWidget {
  const AccountDrawer({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final layout = ref.watch(accountLayoutProvider);
    final viewer = layout.isLoading ? null : layout.asData?.value.viewer;
    final signedIn = viewer?.isAuthenticated == true;
    final colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    final card = signedIn ? ref.watch(accountCardProvider(viewer!.id)) : null;
    final user = card?.isLoading == true ? null : card?.asData?.value;
    void open(String path) {
      Navigator.of(context).pop();
      context.push(path);
    }

    Widget connection(String label, int? count, String stream) => TextButton(
      style: TextButton.styleFrom(
        foregroundColor: colors.baseContent,
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: () => open('/profile?stream=$stream'),
      child: GfText.rich(
        TextSpan(
          children: [
            TextSpan(
              text: count == null ? '—' : formatNumber(count),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(
              text: ' $label',
              style: TextStyle(color: colors.iconMuted),
            ),
          ],
        ),
        style: type.small.copyWith(fontSize: 15),
      ),
    );
    Widget entry(
      String icon,
      String title,
      String? path, {
      Widget? trailing,
      VoidCallback? onTap,
    }) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      minTileHeight: 52,
      minLeadingWidth: 22,
      horizontalTitleGap: 16,
      leading: GfSymbol(icon, size: 22, color: colors.textPrimary),
      title: GfText(
        title,
        style: type.bodyStrong.copyWith(
          fontSize: 17,
          height: 1.3,
          color: colors.textPrimary,
        ),
      ),
      trailing: trailing,
      onTap: onTap ?? (path == null ? null : () => open(path)),
    );
    final showModeration =
        signedIn && (viewer!.canAccessAdmin || viewer.isModerator);
    final bool wideFloatingDrawer = MediaQuery.sizeOf(context).width >= 600;
    final BorderRadius drawerRadius = wideFloatingDrawer
        ? BorderRadius.circular(GfRadius.xl)
        : const BorderRadiusDirectional.only(
            topEnd: Radius.circular(GfRadius.xl),
            bottomEnd: Radius.circular(GfRadius.xl),
          ).resolve(Directionality.of(context));
    return Drawer(
      width: (MediaQuery.sizeOf(context).width * .84).clamp(0.0, 400.0),
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      child: Padding(
        padding: wideFloatingDrawer
            ? const EdgeInsets.all(GfSpace.md)
            : EdgeInsets.zero,
        child: GfGlassGroup(
          isolated: true,
          child: GfGlassSurface.regular(
            shape: GfGlassShape.superellipse,
            borderRadius: drawerRadius,
            useSheetBlur: true,
            child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 12),
          children: [
            Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                          borderRadius: BorderRadius.circular(GfRadius.full),
                          onTap: () => open(signedIn ? '/profile' : '/login'),
                    child: GfAvatar(
                      frameColors: decorationColors(
                        context,
                        user?.decoration?.avatarFrame ??
                            viewer?.decoration?.avatarFrame,
                      ),
                      frameAssetUrl: decorationFrameAssetUrl(
                        user?.decoration?.avatarFrame ??
                            viewer?.decoration?.avatarFrame,
                      ),
                      frameScale:
                          (user?.decoration?.avatarFrame ??
                                  viewer?.decoration?.avatarFrame)
                              ?.assetScale ??
                          1.25,
                      src: resolveApiAssetUrl(
                        user?.avatarUrl ?? viewer?.avatarUrl ?? '',
                      ),
                            size: 48,
                    ),
                  ),
                        const SizedBox(height: 12),
                  GfDecoratedName(
                    signedIn
                        ? (user?.nickname.isNotEmpty == true
                              ? user!.nickname
                              : viewer!.username)
                        : 'YourTJ',
                    colors: decorationColors(
                      context,
                      user?.decoration?.nicknameStyle ??
                          viewer?.decoration?.nicknameStyle,
                    ),
                    style: type.title2.copyWith(
                            fontSize: 18,
                      color: colors.textPrimary,
                    ),
                  ),
                  if (signedIn) ...[
                    const SizedBox(height: 2),
                    GfText(
                      '@${viewer!.username}',
                            style: type.subhead.copyWith(
                              color: colors.textSecondary,
                    ),
                          ),
                          const SizedBox(height: 8),
                    Wrap(
                            spacing: 16,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        connection(
                          l10n.accountFollowing,
                          user?.followingCount,
                          'following',
                        ),
                        connection(
                          l10n.accountFollowers,
                          user?.followerCount,
                          'followers',
                        ),
                        if (card?.hasError == true)
                          IconButton(
                            tooltip: l10n.commonRetry,
                                  onPressed: () => ref.invalidate(
                                    accountCardProvider(viewer.id),
                                  ),
                            icon: const GfSymbol('refresh-cw', size: 18),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
                  if (!signedIn)
                    entry('user-round', l10n.loginModeLogin, '/login'),
            if (signedIn) ...[
                    entry(
                      'user-round',
                      l10n.settingsSectionProfile,
                      '/profile',
                    ),
              entry(
                'bookmark',
                l10n.profileBookmarks,
                '/profile?stream=bookmarks',
              ),
              entry('file-text', l10n.draftsTitle, '/drafts'),
              entry('archive', l10n.accountContent, '/my-content'),
              entry('smile', StickerStrings(context).title, '/stickers'),
                    if (showModeration) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: GfDivider(inset: 24, color: colors.separator),
              ),
                      if (viewer.canAccessAdmin)
                entry(
                          'sliders-horizontal',
                          l10n.profileAdmin,
                          '/admin',
                ),
                entry(
                  'shield-check',
                        l10n.profileModeration,
                        '/moderation',
                ),
              ],
            ],
                ],
            ),
              ),
            GfDivider(
              key: drawerSectionDividerKey,
              inset: 24,
              color: colors.separator,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(GfRadius.md),
                      onTap: () => open('/settings'),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: GfControl.touch,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              GfSymbol(
                                'settings',
                                size: 22,
                                color: colors.textPrimary,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: GfText(
                                  l10n.settingsTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.bodyStrong.copyWith(
                                    fontSize: 17,
                                    height: 1.3,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  GfIconButton(
                    key: drawerThemeToggleKey,
                    symbol: colors.isDark ? 'sun' : 'moon',
                    tooltip: l10n.settingsAppearance,
                    iconSize: 22,
                    color: colors.textPrimary,
                    onPressed: () => _showThemeModeSheet(context),
                  ),
                ],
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

Future<void> _showThemeModeSheet(BuildContext context) =>
    showGfBottomSheet<void>(
      context,
      showDragHandle: true,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final l10n = AppLocalizations.of(context);
          final mode = ref.watch(themeModeProvider);
          final colors = GfTheme.colorsOf(context);
          final type = GfTheme.typographyOf(context);
          final hairline = gfHairline(context);
          const choices = <ThemeMode>[
            ThemeMode.system,
            ThemeMode.light,
            ThemeMode.dark,
          ];
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: GfSpace.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    GfSpace.xl,
                    GfSpace.xs,
                    GfSpace.xl,
                    GfSpace.sm,
                  ),
                  child: Semantics(
                    header: true,
                    child: GfText(l10n.settingsAppearance, style: type.title2),
                  ),
                ),
                  RadioGroup<ThemeMode>(
                    groupValue: mode,
                    onChanged: (value) {
                      if (value != null) {
                        ref.read(themeModeProvider.notifier).setMode(value);
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                      for (var i = 0; i < choices.length; i++) ...[
                        if (i > 0)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 56,
                              end: GfSpace.xl,
                            ),
                            child: Container(
                              height: hairline,
                              color: colors.separator,
                            ),
                          ),
                          GfRadioListTile<ThemeMode>(
                          value: choices[i],
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: GfSpace.lg,
                          ),
                          title: GfText(switch (choices[i]) {
                              ThemeMode.system => l10n.settingsLanguageSystem,
                              ThemeMode.light => l10n.settingsThemeLight,
                              ThemeMode.dark => l10n.settingsThemeDark,
                            }, style: type.body),
                          ),
                      ],
                    ],
                    ),
                  ),
                ],
              ),
          );
        },
      ),
    );
