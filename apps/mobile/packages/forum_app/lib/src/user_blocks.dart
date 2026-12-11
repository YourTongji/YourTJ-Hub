import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import '../l10n/app_localizations.dart';
import 'current_user.dart';
import 'providers.dart';
import 'server_messages.dart';

// Kept in memory only, scoped to the current login epoch (retained across
// profile preview opens instead of auto-disposing and refetching on every tap).
final userBlocksProvider = FutureProvider<UserBlocksPayload>((ref) async {
  ref.watch(offlineCacheEpochProvider);
  final owner = await ref.watch(currentUserProvider.future);
  if (owner == null) return const UserBlocksPayload(ownerId: 0, blocks: []);
  final result = await ref.read(userRepositoryProvider).getUserBlocks();
  if (result.ownerId != owner.id) throw StateError('Block list owner changed');
  return result;
});

class UserBlockButton extends ConsumerStatefulWidget {
  const UserBlockButton({
    super.key,
    required this.userId,
    this.moreMenu = false,
  });
  final int userId;
  final bool moreMenu;
  @override
  ConsumerState<UserBlockButton> createState() => _UserBlockButtonState();
}

class _UserBlockButtonState extends ConsumerState<UserBlockButton> {
  bool _busy = false;
  Future<void> _change(bool blocked) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await changeUserBlock(
        context,
        ref,
        userId: widget.userId,
        blocked: blocked,
      );
    } catch (error) {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        showGfToast(context, resolveErrorMessage(l10n, error), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    if (user.isLoading ||
        user.valueOrNull == null ||
        user.valueOrNull!.id == widget.userId) {
      return const SizedBox.shrink();
    }
    final list = ref.watch(userBlocksProvider);
    final epoch = ref.watch(offlineCacheEpochProvider);
    final l10n = AppLocalizations.of(context);
    final blocked =
        list.valueOrNull?.blocks.any(
          (item) => item.targetUserId == widget.userId,
        ) ??
        false;
    final label = list.hasError
        ? l10n.commonRetry
        : blocked
        ? l10n.userUnblock
        : l10n.userBlock;
    if (widget.moreMenu) {
      return GfPopupMenuButton<String>(
        tooltip: l10n.profileMore,
        icon: const GfSymbol('ellipsis'),
        useRootNavigator: true,
        enabled: !_busy,
        onSelected: (_) {
          if (epoch != ref.read(offlineCacheEpochProvider)) return;
          if (list.hasError) {
            ref.invalidate(userBlocksProvider);
          } else {
            _change(!blocked);
          }
        },
        itemBuilder: (_) => [
          GfPopupMenuItem<String>(
            value: 'block',
            enabled: !list.isLoading,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GfSymbol(
                  list.hasError
                      ? 'refresh-cw'
                      : blocked
                      ? 'user-round-check'
                      : 'eye-off',
                  size: GfIconSize.md,
                ),
                const SizedBox(width: 12),
                Flexible(child: GfText(label)),
              ],
            ),
          ),
        ],
      );
    }
    return IconButton(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      tooltip: list.hasError
          ? l10n.commonRetry
          : blocked
          ? l10n.userUnblock
          : l10n.userBlock,
      icon: GfSymbol(blocked ? 'user-round-check' : 'eye-off', size: 22),
      onPressed: _busy || list.isLoading
          ? null
          : list.hasError
          ? () => ref.invalidate(userBlocksProvider)
          : () => _change(!blocked),
    );
  }
}

Future<void> changeUserBlock(
  BuildContext context,
  WidgetRef ref, {
  required int userId,
  required bool blocked,
}) async {
  final epoch = ref.read(offlineCacheEpochProvider);
  final l10n = AppLocalizations.of(context);
  final approved = await showGfAlertDialog<bool>(
    context,
    builder: (ctx) => GfAlertDialog(
      title: GfText(blocked ? l10n.userBlock : l10n.userUnblock),
      content: GfText(l10n.userBlockExplanation),
      actions: [
        GfDialogAction(
          onPressed: () => Navigator.pop(ctx, false),
          child: GfText(l10n.commonCancel),
        ),
        GfDialogAction(
          destructive: blocked,
          filled: true,
          onPressed: () => Navigator.pop(ctx, true),
          child: GfText(blocked ? l10n.userBlock : l10n.userUnblock),
        ),
      ],
    ),
  );
  if (!context.mounted ||
      approved != true ||
      epoch != ref.read(offlineCacheEpochProvider)) {
    return;
  }
  await ref.read(userRepositoryProvider).setUserBlock(userId, blocked);
  if (!context.mounted || epoch != ref.read(offlineCacheEpochProvider)) {
    return;
  }
  ref.invalidate(userBlocksProvider);
}

Future<void> showBlockedUsers(BuildContext context) => showGfAlertDialog<void>(
  context,
  barrierDismissible: true,
  builder: (_) => const _BlockedUsersDialog(),
);

class _BlockedUsersDialog extends ConsumerWidget {
  const _BlockedUsersDialog();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final hairline = gfHairline(context);
    return GfAlertDialog(
      title: GfText(l10n.userBlocks),
      content: ref
          .watch(userBlocksProvider)
          .when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: GfSpace.lg),
              child: Center(child: GfLoadingIndicator(small: true)),
            ),
            error: (error, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GfText(resolveErrorMessage(l10n, error)),
                const SizedBox(height: GfSpace.md),
                GfButton(
                  label: l10n.commonRetry,
                  variant: GfButtonVariant.secondary,
                  size: GfButtonSize.small,
                  onPressed: () => ref.invalidate(userBlocksProvider),
                ),
              ],
            ),
            data: (data) => data.blocks.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: GfSpace.sm),
                    child: GfText(l10n.userBlocksEmpty),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < data.blocks.length; i++) ...[
                        if (i > 0)
                          Container(height: hairline, color: colors.separator),
                        GfSettingRow(
                          title: data.blocks[i].username.isEmpty
                              ? '#${data.blocks[i].targetUserId}'
                              : data.blocks[i].username,
                          trailing: UserBlockButton(
                            userId: data.blocks[i].targetUserId,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
      actions: [
        GfButton(
          label: l10n.commonClose,
          variant: GfButtonVariant.secondary,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
