import 'dart:async';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../providers.dart';
import '../server_messages.dart';
import '../widgets/status_views.dart';
import 'unread_display.dart';

class UnreadDisplaySettings extends ConsumerStatefulWidget {
  const UnreadDisplaySettings({super.key});
  @override
  ConsumerState<UnreadDisplaySettings> createState() =>
      _UnreadDisplaySettingsState();
}

class _UnreadDisplaySettingsState extends ConsumerState<UnreadDisplaySettings> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(unreadDisplayProvider.notifier).load());
  }

  Future<void> _save(bool numbers) => _saveChange(
    () => ref
        .read(unreadDisplayProvider.notifier)
        .update(numbers ? UnreadBadgeStyle.number : UnreadBadgeStyle.dot),
  );

  Future<void> _saveChange(Future<bool> Function() change) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    final saved = await change();
    if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
    final error = ref.read(unreadDisplayProvider).error;
    if (!saved && error != null) {
      showGfToast(
        context,
        resolveErrorMessage(AppLocalizations.of(context), error),
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(unreadDisplayProvider);
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    if (!state.loaded) {
      return GfListSection(
        header: l.unreadStyleTitle,
        margin: EdgeInsets.zero,
        children: [
          if (state.error != null)
            GfErrorRetry(
              message: resolveErrorMessage(l, state.error!),
              onRetry: () =>
                  unawaited(ref.read(unreadDisplayProvider.notifier).load()),
            )
          else
            const Padding(
              padding: EdgeInsets.all(GfSpace.lg),
              child: Center(child: GfLoadingIndicator(small: true)),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GfListSection(
          header: l.unreadStyleTitle,
          footer: l.unreadStyleHint,
          margin: EdgeInsets.zero,
          children: [
            GfSwitchRow(
              key: const Key('unread-style-switch'),
              symbol: 'bell',
              title: l.unreadStyleNumbers,
              value: state.style == UnreadBadgeStyle.number,
              enabled: !state.saving,
              onChanged: _save,
            ),
          ],
        ),
        const SizedBox(height: GfSpace.section),
        GfListSection(
          header: l.unreadBadgeCategoriesTitle,
          footer: l.unreadBadgeCategoriesHint,
          margin: EdgeInsets.zero,
          children: [
            for (final category in notificationBadgeCategories)
              GfSwitchRow(
                key: Key('unread-category-$category'),
                title: switch (category) {
                  'replies' => l.notificationsReplies,
                  'mentions' => l.notificationsMentions,
                  'likes' => l.notificationsLikes,
                  'following' => l.notificationsFollowing,
                  _ => l.notificationsSystem,
                },
                value: state.categories.contains(category),
                enabled: !state.saving,
                onChanged: (enabled) => _saveChange(() {
                  final selected = {...state.categories};
                  if (enabled) {
                    selected.add(category);
                  } else {
                    selected.remove(category);
                  }
                  return ref
                      .read(unreadDisplayProvider.notifier)
                      .updateCategories(
                        notificationBadgeCategories
                            .where(selected.contains)
                            .toList(),
                      );
                }),
              ),
          ],
        ),
        if (state.saving)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                GfSpace.lg,
                GfSpace.sm,
                GfSpace.lg,
                0,
              ),
              child: GfText(
                l.unreadStyleSaving,
                style: type.caption.copyWith(color: colors.textSecondary),
              ),
            ),
          ),
        if (state.error != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: GfSpace.md),
              child: GfStatusMessage(
                message: resolveErrorMessage(l, state.error!),
              ),
            ),
          ),
      ],
    );
  }
}
