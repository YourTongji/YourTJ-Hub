import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../question_state.dart';

class QuestionSolution extends ConsumerStatefulWidget {
  const QuestionSolution({
    super.key,
    required this.topicId,
    required this.solved,
    required this.canManage,
    required this.onChanged,
  });

  final int topicId;
  final bool solved;
  final bool canManage;
  final ValueChanged<bool> onChanged;

  @override
  ConsumerState<QuestionSolution> createState() => _QuestionSolutionState();
}

class _QuestionSolutionState extends ConsumerState<QuestionSolution> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _update() async {
    if (!widget.canManage || _saving) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    final topicId = widget.topicId;
    final next = !widget.solved;
    bool current() =>
        mounted &&
        widget.topicId == topicId &&
        epoch == ref.read(offlineCacheEpochProvider);
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await ref
          .read(topicRepositoryProvider)
          .setTopicSolution(topicId: topicId, solved: next);
    } catch (_) {
      if (current()) setState(() => _failed = true);
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!current()) return;
    ref.read(questionChangeProvider.notifier).state = QuestionChange(
      topicId,
      next,
    );
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canManage && !widget.solved) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GfSpace.gutter,
        0,
        GfSpace.gutter,
        GfSpace.sm,
      ),
      child: Wrap(
        spacing: GfSpace.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (widget.solved)
            GfChip(label: l.questionSolved, color: colors.success),
          if (widget.canManage)
            GfButton(
              label: widget.solved ? l.questionReopen : l.questionMarkSolved,
              icon: GfSymbol(widget.solved ? 'undo-2' : 'circle-check'),
              size: GfButtonSize.small,
              loading: _saving,
              variant: widget.solved
                  ? GfButtonVariant.secondary
                  : GfButtonVariant.primary,
              onPressed: _update,
            ),
          if (_failed && widget.canManage)
            Semantics(
              key: const Key('question-error'),
              liveRegion: true,
              child: GfText(
                l.questionFailed,
                style: GfTheme.typographyOf(
                  context,
                ).caption.copyWith(color: colors.error),
              ),
            ),
        ],
      ),
    );
  }
}
