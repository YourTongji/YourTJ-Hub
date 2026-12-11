import '../../private_notes.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../server_messages.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/status_views.dart';

class PostHistorySheet extends ConsumerStatefulWidget {
  const PostHistorySheet({super.key, required this.postId});
  final int postId;
  @override
  ConsumerState<PostHistorySheet> createState() => _PostHistorySheetState();
}

class _PostHistorySheetState extends ConsumerState<PostHistorySheet> {
  final _versions = <PostRevision>[];
  final _expandedVersions = <int>{};
  bool _loading = false;
  bool _hasMore = true;
  int _before = 0;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading || !_hasMore) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(postRepositoryProvider)
          .revisions(postId: widget.postId, beforeVersion: _before);
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      if (page.postId != widget.postId) {
        throw StateError('Unexpected post history');
      }
      setState(() {
        final seen = _versions.map((v) => v.version).toSet();
        _versions.addAll(page.versions.where((v) => seen.add(v.version)));
        _versions.sort((a, b) => b.version.compareTo(a.version));
        _hasMore =
            page.hasMore &&
            page.beforeVersion > 0 &&
            (_before == 0 || page.beforeVersion < _before);
        _before = page.beforeVersion;
      });
    } catch (error) {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        setState(
          () =>
              _error = resolveErrorMessage(AppLocalizations.of(context), error),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    ref.listen(offlineCacheEpochProvider, (_, _) {
      if (mounted) Navigator.pop(context);
    });
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .8,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(
                GfSpace.gutter,
                GfSpace.xs,
                GfSpace.sm,
                GfSpace.sm,
              ),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: colors.separator,
                    width: gfHairline(context),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GfText(
                      l10n.topicHistory,
                      style: typography.title3.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  GfIconButton(
                    tooltip: l10n.commonClose,
                    symbol: 'x',
                    size: GfControl.touch,
                    iconSize: GfIconSize.md,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(GfSpace.gutter),
                children: [
                  for (final version in _versions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: GfSpace.md),
                      child: Material(
                        color: colors.surfaceTonal,
                        borderRadius: BorderRadius.circular(GfRadius.md),
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          key: ValueKey(version.version),
                          shape: const Border(),
                          collapsedShape: const Border(),
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: GfSpace.lg,
                            vertical: GfSpace.xs,
                          ),
                          initiallyExpanded: _expandedVersions.contains(
                            version.version,
                          ),
                          onExpansionChanged: (expanded) => setState(() {
                            if (expanded) {
                              _expandedVersions.add(version.version);
                            } else {
                              _expandedVersions.remove(version.version);
                            }
                          }),
                          trailing: AnimatedRotation(
                            turns: _expandedVersions.contains(version.version)
                                ? .5
                                : 0,
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : GfMotion.content,
                            child: GfSymbol(
                              'chevron-down',
                              size: GfIconSize.md,
                              color: colors.textSecondary,
                            ),
                          ),
                          title: GfText(
                            'v${version.version} · ${privateDisplayName(context, version.editor.id, version.editor.username, version.editor.nickname)}',
                            style: typography.bodyStrong.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          subtitle: GfText(
                            version.createdAt,
                            style: typography.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            GfSpace.lg,
                            0,
                            GfSpace.lg,
                            GfSpace.md,
                          ),
                          children: [
                            version.content.isEmpty
                                ? GfText(
                                    l10n.topicHistoryUnavailable,
                                    style: typography.subhead.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  )
                                : GfMarkdownView(
                                    data: version.content,
                                    selectable: true,
                                  ),
                          ],
                        ),
                      ),
                    ),
                  if (_error != null)
                    GfErrorRetry(message: _error!, onRetry: _load),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(GfSpace.lg),
                      child: Center(child: GfProgressIndicator()),
                    ),
                  if (!_loading && _error == null && _versions.isEmpty)
                    GfEmpty(message: l10n.topicHistoryEmpty),
                  if (_hasMore)
                    GfListFooter(
                      progressKey: _versions.length,
                      loading: _loading,
                      error: _error,
                      hasMore: _hasMore,
                      onLoadMore: _load,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
