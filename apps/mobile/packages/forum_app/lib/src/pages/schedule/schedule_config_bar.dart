import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../schedule/schedule_store.dart';
import '../../server_messages.dart';
import 'major_picker.dart';

/// Page-local task track shared across compact tabs and Duo inspector panes.
enum ScheduleTask { filters, candidates, selected, timetable }

/// 方案条：横向 chips（方案 N）+ 新建玻璃球。
class SchedulePlanBar extends ConsumerWidget {
  const SchedulePlanBar({
    super.key,
    required this.notifier,
    required this.state,
    this.compact = false,
  });

  final ScheduleStoreNotifier notifier;
  final ScheduleState state;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (final PkPlan plan in state.plans)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _PlanChip(
                      label: plan.name,
                      active: plan.id == state.activePlanId,
                      onTap: () => notifier.switchPlan(plan.id),
                      onLongPress: () =>
                          showSchedulePlanMenu(context, notifier, state, plan),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        GfGlassIconButton.regular(
          symbol: 'plus',
          size: compact ? 38 : 40,
          iconSize: 20,
          tooltip: l10n.schedulePlanNew,
          onPressed:
              state.plans.length >=
                  (ref.watch(rewardAccessProvider)?.planLimit ?? kMaxPlans)
              ? null
              : notifier.createPlan,
        ),
      ],
    );
  }
}

class _PlanChip extends StatelessWidget {
  const _PlanChip({
    required this.label,
    required this.active,
    required this.onTap,
    required this.onLongPress,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfRadii radii = GfTheme.radiiOf(context);
    return Material(
      color: active ? colors.primary : colors.base100,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.selector),
        side: active ? BorderSide.none : BorderSide(color: colors.line),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(radii.selector),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: GfText(
            label,
            style: TextStyle(
              color: active ? colors.primaryContent : colors.baseContent,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the unified Liquid Glass sheet for renaming, clearing, or deleting a
/// schedule [plan].
Future<void> showSchedulePlanMenu(
  BuildContext context,
  ScheduleStoreNotifier notifier,
  ScheduleState state,
  PkPlan plan,
) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  await showGfBottomSheet<void>(
    context,
    builder: (BuildContext sheetContext) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: GfText(
              plan.name,
              style: GfTheme.typographyOf(sheetContext).title3,
            ),
          ),
          GfMenuItem(
            label: l10n.schedulePlanRename,
            symbol: 'square-pen',
            onTap: () {
              Navigator.of(sheetContext).pop();
              _promptRenamePlan(context, notifier, plan);
            },
          ),
          GfMenuItem(
            label: l10n.schedulePlanClear,
            symbol: 'trash-2',
            onTap: () {
              Navigator.of(sheetContext).pop();
              notifier.clearActivePlan();
            },
          ),
          GfMenuItem(
            label: l10n.schedulePlanDelete,
            symbol: 'trash-2',
            variant: GfMenuItemVariant.danger,
            onTap: () {
              Navigator.of(sheetContext).pop();
              _confirmDeletePlan(context, notifier, plan);
            },
          ),
          const SizedBox(height: 4),
        ],
      ),
    ),
  );
}

Future<void> _promptRenamePlan(
  BuildContext context,
  ScheduleStoreNotifier notifier,
  PkPlan plan,
) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final TextEditingController controller = TextEditingController(
    text: plan.name,
  );
  await showGfBottomSheet<void>(
    context,
    keyboardAware: true,
    builder: (BuildContext sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            GfText(
              l10n.schedulePlanRename,
              style: GfTheme.typographyOf(sheetContext).heading,
            ),
            const SizedBox(height: 10),
            GfInput(
              controller: controller,
              autofocus: true,
              labelText: l10n.schedulePlanRename,
              textInputAction: TextInputAction.done,
              onSubmitted: (String value) {
                notifier.renamePlan(plan.id, value);
                Navigator.of(sheetContext).pop();
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                GfButton(
                  label: l10n.commonCancel,
                  variant: GfButtonVariant.ghost,
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
                GfButton(
                  label: l10n.commonSave,
                  onPressed: () {
                    notifier.renamePlan(plan.id, controller.text);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _confirmDeletePlan(
  BuildContext context,
  ScheduleStoreNotifier notifier,
  PkPlan plan,
) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  await showGfAlertDialog<void>(
    context,
    builder: (BuildContext sheetContext) => GfAlertDialog(
      title: GfText(l10n.schedulePlanDelete),
      content: GfText(plan.name),
      actions: <Widget>[
        GfButton(
          label: l10n.commonCancel,
          variant: GfButtonVariant.ghost,
          onPressed: () => Navigator.pop(sheetContext),
        ),
        GfButton(
          label: l10n.schedulePlanDelete,
          variant: GfButtonVariant.danger,
          onPressed: () {
            notifier.deletePlan(plan.id);
            Navigator.pop(sheetContext);
          },
        ),
      ],
    ),
  );
}

/// 折叠态配置行：单行摘要，点击展开。
class ScheduleCollapsedConfigRow extends StatelessWidget {
  const ScheduleCollapsedConfigRow({
    super.key,
    required this.calendarName,
    required this.state,
    required this.onTap,
  });

  final String calendarName;
  final ScheduleState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final GfRadii radii = GfTheme.radiiOf(context);
    final PkMajorSelection sel = state.majorSelected;
    final String major = (sel.majorName ?? '').isNotEmpty
        ? sel.majorName!
        : (sel.major ?? '');
    final List<String> parts = <String>[
      if (calendarName.isNotEmpty) calendarName,
      if (sel.grade != null) l10n.scheduleGradeYear('${sel.grade}'),
      if (major.isNotEmpty) major,
    ];
    final String summary = parts.isEmpty
        ? '${l10n.scheduleTerm} · ${l10n.scheduleGrade} · ${l10n.scheduleMajor}'
        : parts.join(' · ');
    return Material(
      color: colors.base100,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.box),
        side: BorderSide(color: colors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radii.box),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: GfText(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              GfSymbol('chevron-down', size: 20, color: colors.iconMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// 展开态配置行：学期 / 年级 / 专业三个选择器（底部弹层）。
class ScheduleConfigRow extends ConsumerWidget {
  const ScheduleConfigRow({
    super.key,
    required this.calendars,
    required this.state,
    required this.notifier,
  });

  final List<PkCalendarItem> calendars;
  final ScheduleState state;
  final ScheduleStoreNotifier notifier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final PkMajorSelection sel = state.majorSelected;
    return Container(
      decoration: BoxDecoration(
        color: GfTheme.colorsOf(context).base100,
        borderRadius: BorderRadius.circular(GfTheme.radiiOf(context).field),
        border: Border.all(color: GfTheme.colorsOf(context).line),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _ConfigSelector(
              label: l10n.scheduleTerm,
              value: _calendarName(sel.calendarId),
              placeholder: l10n.scheduleTerm,
              onTap: () => _pickTerm(context, ref, l10n, sel),
            ),
          ),
          const _SelectorDivider(),
          Expanded(
            child: _ConfigSelector(
              label: l10n.scheduleGrade,
              value: sel.grade == null
                  ? ''
                  : l10n.scheduleGradeYear('${sel.grade}'),
              placeholder: l10n.scheduleGrade,
              onTap: sel.calendarId == null
                  ? null
                  : () => _pickGrade(context, ref, l10n, sel),
            ),
          ),
          const _SelectorDivider(),
          Expanded(
            child: _ConfigSelector(
              label: l10n.scheduleMajor,
              value: (sel.majorName ?? '').isNotEmpty
                  ? sel.majorName!
                  : (sel.major ?? ''),
              placeholder: l10n.scheduleMajor,
              onTap: sel.calendarId == null || sel.grade == null
                  ? null
                  : () => _pickMajor(context, ref, l10n, sel),
            ),
          ),
        ],
      ),
    );
  }

  String _calendarName(int? calendarId) {
    for (final PkCalendarItem calendar in calendars) {
      if (calendar.calendarId == calendarId) return calendar.calendarName;
    }
    return '';
  }

  bool _sameSelection(PkMajorSelection a, PkMajorSelection b) =>
      a.calendarId == b.calendarId && a.grade == b.grade && a.major == b.major;

  bool _current(
    BuildContext context,
    WidgetRef ref,
    PkMajorSelection previous,
    int epoch,
  ) =>
      context.mounted &&
      ref.read(offlineCacheEpochProvider) == epoch &&
      _sameSelection(ref.read(scheduleStoreProvider).majorSelected, previous);

  Future<void> _applySelection(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    PkMajorSelection previous,
    PkMajorSelection next,
    int epoch,
    String targetLabel,
  ) async {
    if (!_current(context, ref, previous, epoch) ||
        _sameSelection(previous, next)) {
      return;
    }
    final List<PkPlan> plans = ref.read(scheduleStoreProvider).plans;
    final String snapshot = jsonEncode(
      plans.map((PkPlan p) => p.toJson()).toList(),
    );
    bool plansCurrent() =>
        snapshot ==
        jsonEncode(
          ref
              .read(scheduleStoreProvider)
              .plans
              .map((PkPlan p) => p.toJson())
              .toList(),
        );
    final List<PkPlan> affected = plans
        .where(
          (PkPlan p) =>
              p.stagedCourses.isNotEmpty ||
              p.selectedCourses.isNotEmpty ||
              p.customEvents.isNotEmpty,
        )
        .toList();
    if (affected.isNotEmpty) {
      var decided = false;
      void decide(BuildContext dialogContext, bool confirmed) {
        if (decided) return;
        decided = true;
        Navigator.pop(dialogContext, confirmed);
      }

      final bool? confirmed = await showGfAlertDialog<bool>(
        context,
        builder: (BuildContext dialogContext) => GfAlertDialog(
          title: GfText(l10n.scheduleConfigChangeTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                GfText(targetLabel),
                const SizedBox(height: 12),
                GfText(
                  l10n.scheduleConfigChangeBody(
                    affected.length,
                    affected.fold(
                      0,
                      (int sum, PkPlan p) => sum + p.stagedCourses.length,
                    ),
                    affected.fold(
                      0,
                      (int sum, PkPlan p) => sum + p.customEvents.length,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final PkPlan plan in plans)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GfText(
                      l10n.scheduleConfigChangePlan(
                        plan.name,
                        plan.stagedCourses.length,
                        plan.customEvents.length,
                      ),
                    ),
                  ),
                GfText(l10n.scheduleConfigChangeSync),
              ],
            ),
          ),
          actions: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                GfDialogAction(
                  onPressed: () => decide(dialogContext, false),
                  child: GfText(l10n.commonCancel),
                ),
                const SizedBox(height: 8),
                GfDialogAction(
                  destructive: true,
                  onPressed: () => decide(dialogContext, true),
                  child: GfText(l10n.scheduleConfigChangeConfirm),
                ),
              ],
            ),
          ],
        ),
      );
      if (!context.mounted ||
          confirmed != true ||
          !_current(context, ref, previous, epoch)) {
        return;
      }
      if (!plansCurrent()) {
        showGfToast(context, l10n.scheduleConfigChangeUpdated, error: true);
        return;
      }
    }
    final bool saved = await ref
        .read(scheduleStoreProvider.notifier)
        .setMajorSelection(
          next,
          canWrite: () =>
              _current(context, ref, previous, epoch) && plansCurrent(),
        );
    if (!context.mounted || ref.read(offlineCacheEpochProvider) != epoch) {
      return;
    }
    if (!saved) showGfToast(context, l10n.draftLocalSaveFailed, error: true);
  }

  Future<void> _pickTerm(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    PkMajorSelection sel,
  ) async {
    final int epoch = ref.read(offlineCacheEpochProvider);
    final List<PkCalendarItem> options;
    try {
      options = calendars.isNotEmpty
          ? calendars
          : await ref.read(pkRepositoryProvider).calendars();
    } catch (error) {
      if (context.mounted && _current(context, ref, sel, epoch)) {
        showGfToast(context, resolveErrorMessage(l10n, error), error: true);
      }
      return;
    }
    if (!context.mounted ||
        options.isEmpty ||
        !_current(context, ref, sel, epoch)) {
      return;
    }
    final PkCalendarItem? picked = await showGfBottomSheet<PkCalendarItem>(
      context,
      builder: (_) => _ListPickerSheet<PkCalendarItem>(
        title: l10n.scheduleTerm,
        items: options,
        labelOf: (PkCalendarItem item) => item.calendarName,
        selectedOf: (PkCalendarItem item) => item.calendarId == sel.calendarId,
      ),
    );
    if (!context.mounted ||
        picked == null ||
        picked.calendarId == sel.calendarId ||
        !_current(context, ref, sel, epoch)) {
      return;
    }
    await _applySelection(
      context,
      ref,
      l10n,
      sel,
      PkMajorSelection(calendarId: picked.calendarId),
      epoch,
      picked.calendarName,
    );
  }

  Future<void> _pickGrade(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    PkMajorSelection sel,
  ) async {
    final int epoch = ref.read(offlineCacheEpochProvider);
    final PkGradeList grades;
    try {
      grades = await ref
          .read(pkRepositoryProvider)
          .grades(calendarId: sel.calendarId!);
    } catch (error) {
      if (context.mounted && _current(context, ref, sel, epoch)) {
        showGfToast(context, resolveErrorMessage(l10n, error), error: true);
      }
      return;
    }
    if (!context.mounted || !_current(context, ref, sel, epoch)) {
      return;
    }
    final int? picked = await showGfBottomSheet<int>(
      context,
      builder: (_) => _ListPickerSheet<int>(
        title: l10n.scheduleGrade,
        items: grades.gradeList,
        labelOf: (int grade) => l10n.scheduleGradeYear('$grade'),
        selectedOf: (int grade) => grade == sel.grade,
      ),
    );
    if (!context.mounted ||
        picked == null ||
        picked == sel.grade ||
        !_current(context, ref, sel, epoch)) {
      return;
    }
    await _applySelection(
      context,
      ref,
      l10n,
      sel,
      PkMajorSelection(calendarId: sel.calendarId, grade: picked),
      epoch,
      l10n.scheduleGradeYear('$picked'),
    );
  }

  Future<void> _pickMajor(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    PkMajorSelection sel,
  ) async {
    final int epoch = ref.read(offlineCacheEpochProvider);
    final List<PkMajor> majors;
    try {
      majors = await ref
          .read(pkRepositoryProvider)
          .majors(grade: sel.grade!, calendarId: sel.calendarId!);
    } catch (error) {
      if (context.mounted && _current(context, ref, sel, epoch)) {
        showGfToast(context, resolveErrorMessage(l10n, error), error: true);
      }
      return;
    }
    if (!context.mounted || !_current(context, ref, sel, epoch)) {
      return;
    }
    final PkMajor? picked = await showGfBottomSheet<PkMajor>(
      context,
      keyboardAware: true,
      builder: (_) => ScheduleMajorPicker(
        items: majors,
        selectedCode: sel.major,
        contextLabel: <String>[
          _calendarName(sel.calendarId),
          l10n.scheduleGradeYear('${sel.grade}'),
        ].where((String value) => value.isNotEmpty).join(' · '),
      ),
    );
    if (!context.mounted ||
        picked == null ||
        picked.code == sel.major ||
        !_current(context, ref, sel, epoch)) {
      return;
    }
    await _applySelection(
      context,
      ref,
      l10n,
      sel,
      PkMajorSelection(
        calendarId: sel.calendarId,
        grade: sel.grade,
        major: picked.code,
        majorName: picked.name,
      ),
      epoch,
      picked.name,
    );
  }
}

class _SelectorDivider extends StatelessWidget {
  const _SelectorDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: GfTheme.colorsOf(context).line,
    );
  }
}

class _ConfigSelector extends StatelessWidget {
  const _ConfigSelector({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
  });

  final String label;
  final String value;
  final String placeholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final bool hasValue = value.isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(GfRadius.xs),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  GfText(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: colors.iconMuted,
                    ),
                  ),
                  const SizedBox(height: 1),
                  GfText(
                    hasValue ? value : placeholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: hasValue ? colors.baseContent : colors.iconMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 2),
            GfSymbol('chevron-down', size: 18, color: colors.iconMuted),
          ],
        ),
      ),
    );
  }
}

/// 通用单项选择 sheet。
class _ListPickerSheet<T> extends StatelessWidget {
  const _ListPickerSheet({
    required this.title,
    required this.items,
    required this.labelOf,
    required this.selectedOf,
  });

  final String title;
  final List<T> items;
  final String Function(T item) labelOf;
  final bool Function(T item) selectedOf;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: GfText(title, style: GfTheme.typographyOf(context).title3),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: <Widget>[
                for (final T item in items)
                  ListTile(
                    dense: true,
                    title: GfText(
                      labelOf(item),
                      style: TextStyle(fontSize: 14, color: colors.baseContent),
                    ),
                    trailing: selectedOf(item)
                        ? GfSymbol('check', size: 18, color: colors.primary)
                        : null,
                    onTap: () => Navigator.of(context).pop(item),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// 过期横幅：教务数据已更新，点击同步。
class ScheduleDataOutdatedBanner extends StatelessWidget {
  const ScheduleDataOutdatedBanner({
    super.key,
    required this.loading,
    required this.onTap,
  });

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final GfRadii radii = GfTheme.radiiOf(context);
    return Material(
      color: colors.warning.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.box),
        side: BorderSide(color: colors.warning.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(radii.box),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              GfSymbol('circle-alert', size: 18, color: colors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: GfText(
                  l10n.scheduleDataOutdated,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (loading)
                const GfLoadingIndicator(small: true)
              else
                GfText(
                  l10n.scheduleSyncLatest,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One page-local task track; every region uses the same schedule store.
class ScheduleTaskTabs extends StatelessWidget {
  const ScheduleTaskTabs({
    super.key,
    required this.task,
    required this.onSelected,
  });

  final ScheduleTask task;
  final ValueChanged<ScheduleTask> onSelected;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return GfTabBar(
      tabs: <GfTab>[
        GfTab(label: l10n.scheduleFilters, value: ScheduleTask.filters),
        GfTab(label: l10n.scheduleCandidates, value: ScheduleTask.candidates),
        GfTab(label: l10n.scheduleSelected, value: ScheduleTask.selected),
        GfTab(label: l10n.scheduleTabTimetable, value: ScheduleTask.timetable),
      ],
      selected: task,
      onSelected: (Object value) => onSelected(value as ScheduleTask),
    );
  }
}

/// 底部统计卡（当前方案）。
class ScheduleStatsFooter extends StatelessWidget {
  const ScheduleStatsFooter({super.key, required this.state});

  final ScheduleState state;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final ScheduleStats stats = state.stats;
    final String creditText = stats.totalCredit.toStringAsFixed(
      stats.totalCredit % 1 == 0 ? 0 : 1,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: <Widget>[
          GfText(
            l10n.scheduleStatsCourses(stats.courseCount),
            style: TextStyle(
              color: colors.baseContent,
              fontWeight: FontWeight.w600,
            ),
          ),
          GfText(
            '$creditText ${l10n.scheduleStatsCredits}',
            style: TextStyle(color: colors.iconMuted),
          ),
          GfText(
            '${stats.totalHours} ${l10n.scheduleStatsHours}',
            style: TextStyle(color: colors.iconMuted),
          ),
          GfText(
            '${stats.conflictCount} ${l10n.scheduleStatsConflicts}',
            style: TextStyle(
              color: stats.conflictCount > 0 ? colors.error : colors.iconMuted,
            ),
          ),
        ],
      ),
    );
  }
}
