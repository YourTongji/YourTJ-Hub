import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';

typedef PostSolutionChanged =
    void Function(int postId, bool isSolution, bool topicSolved);

/// Owner-only checkbox that marks or clears a reply floor as a solution.
class PostSolutionCheck extends ConsumerStatefulWidget {
  const PostSolutionCheck({
    super.key,
    required this.postId,
    required this.isSolution,
    required this.onChanged,
  });

  final int postId;
  final bool isSolution;
  final PostSolutionChanged onChanged;

  @override
  ConsumerState<PostSolutionCheck> createState() => _PostSolutionCheckState();
}

class _PostSolutionCheckState extends ConsumerState<PostSolutionCheck> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _toggle() async {
    if (_saving) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    final postId = widget.postId;
    final next = !widget.isSolution;
    bool current() =>
        mounted &&
        widget.postId == postId &&
        epoch == ref.read(offlineCacheEpochProvider);
    setState(() {
      _saving = true;
      _failed = false;
    });
    late final ({int topicId, bool solved}) result;
    try {
      result = await ref
          .read(topicRepositoryProvider)
          .setPostSolution(postId: postId, solved: next);
    } catch (_) {
      if (current()) setState(() => _failed = true);
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!current()) return;
    widget.onChanged(postId, next, result.solved);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final label = widget.isSolution
        ? l.questionSolutionUnmark
        : l.questionSolutionMark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Tooltip(
          message: label,
          child: SizedBox(
            width: 24,
            height: 24,
            child: Checkbox(
              key: Key('post-solution-check-${widget.postId}'),
              value: widget.isSolution,
              onChanged: _saving ? null : (_) => _toggle(),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              activeColor: colors.success,
              side: BorderSide(color: colors.success, width: 1.5),
              semanticLabel: label,
            ),
          ),
        ),
        if (_failed) ...<Widget>[
          const SizedBox(width: 4),
          Semantics(
            key: Key('post-solution-error-${widget.postId}'),
            liveRegion: true,
            child: GfText(
              l.questionFailed,
              style: GfTheme.typographyOf(
                context,
              ).caption.copyWith(color: colors.error),
            ),
          ),
        ],
      ],
    );
  }
}

/// Green tilted stamp shown on a reply floor marked as a solution.
class PostSolutionStamp extends StatelessWidget {
  const PostSolutionStamp({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    return Transform.rotate(
      angle: -0.12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          border: Border.all(color: colors.success, width: 2),
          borderRadius: BorderRadius.circular(4),
        ),
        child: GfText(
          label,
          style: GfTheme.typographyOf(context).caption.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            color: colors.success,
          ),
        ),
      ),
    );
  }
}
