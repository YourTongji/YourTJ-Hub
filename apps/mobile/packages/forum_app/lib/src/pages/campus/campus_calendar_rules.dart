import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import 'campus_helpers.dart';

class CampusCalendarRulesView extends ConsumerStatefulWidget {
  const CampusCalendarRulesView({super.key});
  @override
  ConsumerState<CampusCalendarRulesView> createState() =>
      _CampusCalendarRulesViewState();
}

class _CampusCalendarRulesViewState
    extends ConsumerState<CampusCalendarRulesView> {
  CancelToken? _cancel;
  CampusCalendarRules? _rules;
  Object? _error;
  bool _loading = false;
  bool _expanded = false;
  int _request = 0;
  Future<void> _load(bool expanded) async {
    _expanded = expanded;
    _cancel?.cancel();
    final request = ++_request;
    if (!expanded) {
      setState(() {
        _rules = null;
        _loading = false;
        _error = null;
      });
      return;
    }
    final token = _cancel = CancelToken();
    setState(() {
      _loading = true;
      _error = null;
      _rules = null;
    });
    try {
      final settings = await ref
          .read(campusRepositoryProvider)
          .calendarRules(cancelToken: token);
      if (mounted && request == _request) {
        setState(() => _rules = settings.rules);
      }
    } catch (e) {
      if (mounted && request == _request) setState(() => _error = e);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _cancel?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    String date(String value) =>
        DateFormat.yMMMEd(l.localeName).format(DateTime.parse(value));
    final rules = _rules;
    return ExpansionTile(
      // 必须携带独立 PageStorageKey：campus 各 tab 列表以
      // PageStorageKey('campus-list-$tab') 持久化滚动偏移（double），
      // 无键时本 tile 的展开状态（bool）与之共用同一 PageStorage 标识符，
      // 滚动后重挂载时 initState 的 as bool? 读到 double 直接崩溃。
      key: const PageStorageKey<String>('campus-calendar-rules'),
      tilePadding: EdgeInsets.zero,
      title: GfText(l.campusCalendarRules),
      trailing: AnimatedRotation(
        turns: _expanded ? .5 : 0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : GfMotion.content,
        child: const GfSymbol('chevron-down', size: 20),
      ),
      onExpansionChanged: _load,
      children: [
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) GfText(campusError(l, _error!)),
        if (rules != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: GfText(
              l.campusCalendarRulesHint,
              style: GfTheme.typographyOf(
                context,
              ).caption.copyWith(color: GfTheme.colorsOf(context).textSecondary),
            ),
          ),
          if (rules.holidays.isEmpty && rules.moves.isEmpty)
            GfText(
              l.campusNoCalendarRules,
              style: GfTheme.typographyOf(
                context,
              ).small.copyWith(color: GfTheme.colorsOf(context).textSecondary),
            )
          else
            Material(
              color: GfTheme.colorsOf(context).surfaceTonal,
              borderRadius: BorderRadius.circular(GfRadius.md),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in [
                    ...rules.holidays.map(
                      (h) => (
                        'calendar-x',
                        h.name,
                        '${date(h.startDate)} – ${date(h.endDate)}',
                      ),
                    ),
                    ...rules.moves.map(
                      (m) => (
                        'calendar-days',
                        m.name,
                        l.campusMakeupDate(date(m.fromDate), date(m.toDate)),
                      ),
                    ),
                  ].indexed) ...[
                    if (entry.$1 > 0)
                      GfDivider(
                        inset: GfListSection.iconRowIndent,
                        color: GfTheme.colorsOf(context).separator,
                      ),
                    GfSettingRow(
                      symbol: entry.$2.$1,
                      title: entry.$2.$2,
                      description: entry.$2.$3,
                    ),
                  ],
                ],
              ),
            ),
        ],
      ],
    );
  }
}
