import 'dart:async';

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
    required this.topicId,
    required this.postId,
    required this.isSolution,
    required this.onChanged,
  });

  final int topicId;
  final int postId;
  final bool isSolution;
  final PostSolutionChanged onChanged;

  @override
  ConsumerState<PostSolutionCheck> createState() => _PostSolutionCheckState();
}

class _PostSolutionCheckState extends ConsumerState<PostSolutionCheck> {
  // One write at a time per topic keeps out-of-order responses from
  // overwriting the topic-level solved flag.
  static final Map<int, Future<void>> _queues = <int, Future<void>>{};
  bool _saving = false;

  static Future<({int topicId, bool solved})> _enqueue(
    int topicId,
    Future<({int topicId, bool solved})> Function() task,
  ) {
    final previous = _queues[topicId] ?? Future<void>.value();
    final completer = Completer<({int topicId, bool solved})>();
    final next = previous.catchError((Object _) {}).then((_) async {
      try {
        completer.complete(await task());
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    _queues[topicId] = next;
    next.whenComplete(() {
      if (identical(_queues[topicId], next)) _queues.remove(topicId);
    });
    return completer.future;
  }

  Future<void> _toggle() async {
    if (_saving) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    final repository = ref.read(topicRepositoryProvider);
    final topicId = widget.topicId;
    final postId = widget.postId;
    final next = !widget.isSolution;
    bool current() =>
        mounted &&
        widget.topicId == topicId &&
        widget.postId == postId &&
        epoch == ref.read(offlineCacheEpochProvider);
    setState(() => _saving = true);
    late final ({int topicId, bool solved}) result;
    try {
      result = await _enqueue(
        topicId,
        () => repository.setPostSolution(postId: postId, solved: next),
      );
    } catch (_) {
      if (!mounted ||
          widget.topicId != topicId ||
          widget.postId != postId ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      showGfToast(
        context,
        AppLocalizations.of(context).questionFailed,
        error: true,
      );
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!current() || result.topicId != topicId) return;
    widget.onChanged(postId, next, result.solved);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final label = widget.isSolution
        ? l.questionSolutionUnmark
        : l.questionSolutionMark;
    return Semantics(
      label: label,
      checked: widget.isSolution,
      button: true,
      child: InkWell(
        key: Key('post-solution-tap-${widget.postId}'),
        onTap: _saving ? null : _toggle,
        borderRadius: BorderRadius.circular(GfRadius.full),
        child: SizedBox(
          width: GfControl.touch,
          height: GfControl.touch,
          child: Center(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: Checkbox(
                  key: Key('post-solution-check-${widget.postId}'),
                  value: widget.isSolution,
                  onChanged: (_) {},
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  activeColor: colors.success,
                  side: BorderSide(color: colors.success, width: 1.5),
                ),
              ),
            ),
          ),
        ),
      ),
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
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          border: Border.all(color: colors.success, width: 1.5),
          borderRadius: BorderRadius.circular(3),
        ),
        child: GfText(
          label,
          style: GfTheme.typographyOf(context).caption.copyWith(
            fontSize: 10.5,
            height: 1.15,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            color: colors.success,
          ),
        ),
      ),
    );
  }
}
