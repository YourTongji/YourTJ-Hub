import 'dart:convert';
import 'dart:ui' as ui;

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/schedule/schedule_inspector_pane.dart';
import 'package:forum_app/src/pages/schedule/schedule_page.dart';
import 'package:forum_app/src/pages/schedule/schedule_sheets.dart';
import 'package:forum_app/src/pages/schedule/schedule_side_actions.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/schedule/schedule_store.dart';
import 'package:forum_app/src/widgets/schedule_time_grid.dart';

import 'fixtures/folded_duo.dart';

class _MemoryTokenStorage implements TokenStorage {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> clear() async {}
}

class _FakePkRepository extends PkRepository {
  _FakePkRepository(super.client, {this.reviewBrief});

  final PkReviewBrief? reviewBrief;

  static const List<PkCalendarItem> calendarsFixture = <PkCalendarItem>[
    PkCalendarItem(
      calendarId: 119,
      calendarName: '2025-2026-1',
      startDate: '2025-09-08',
      endDate: '2026-01-16',
    ),
  ];

  @override
  Future<List<PkCalendarItem>> calendars() async => calendarsFixture;

  @override
  Future<SectionTimesPayload?> sectionTimes() async => null;

  @override
  Future<String?> latestUpdate() async => null;

  @override
  Future<PkGradeList> grades({required int calendarId}) async =>
      const PkGradeList(gradeList: <int>[2025, 2024]);

  @override
  Future<List<PkMajor>> majors({required int grade, int? calendarId}) async =>
      const <PkMajor>[PkMajor(code: 'm1', name: '软件工程')];

  @override
  Future<List<PkCourseByMajorItem>> coursesByMajor({
    required int grade,
    required String code,
    required int calendarId,
  }) async => const <PkCourseByMajorItem>[];

  @override
  Future<List<PkOptionalType>> optionalTypes({required int calendarId}) async =>
      const <PkOptionalType>[];

  @override
  Future<List<PkCourseByNatureItem>> coursesByNature({
    required int calendarId,
    required List<int> ids,
  }) async => const <PkCourseByNatureItem>[];

  @override
  Future<List<PkCourseDetailBrief>> courseDetails({
    required int calendarId,
    required String courseCode,
  }) async => const <PkCourseDetailBrief>[];

  @override
  Future<Map<String, List<PkCourseDetailBrief>>> courseDetailsBatch({
    required int calendarId,
    required List<String> courseCodes,
  }) async => const <String, List<PkCourseDetailBrief>>{};

  @override
  Future<PkSearchResult> searchCourses({
    required int calendarId,
    String? courseName,
    String? courseCode,
    String? teacherCode,
    String? teacherName,
    String? campus,
    String? faculty,
  }) async =>
      const PkSearchResult(courses: <PkSearchCourseItem>[], sizeLimit: 0);

  @override
  Future<PkCoursesByTimeResult> coursesByTime({
    required int calendarId,
    required int day,
    required int section,
    bool includeAll = false,
  }) async => PkCoursesByTimeResult(
    auxiliaryReady: true,
    courses: const <PkSearchCourseItem>[],
  );

  @override
  Future<Map<String, List<PkCourseDetailBrief>>> courseInfoSync({
    required int calendarId,
    List<String> majorCourseCodes = const <String>[],
    List<String> otherCourseCodes = const <String>[],
    (int, String)? majorInfo,
  }) async => const <String, List<PkCourseDetailBrief>>{};

  @override
  Future<PkReviewBrief> courseReviewBrief({
    required String courseCode,
    String? teacherName,
    int? calendarId,
    int? teachingClassId,
  }) async =>
      reviewBrief ??
      PkReviewBrief(
        courseId: 42,
        courseCode: courseCode,
        courseName: '高等数学',
        teacherName: teacherName ?? '张老师',
        ratingAvg: 4.7,
        reviewCount: 18,
        classes: const <PkReviewBriefClass>[
          PkReviewBriefClass(
            offeringId: 101,
            classCode: '110001.01',
            teachers: <String>['张老师'],
            ratingAvg: 4.8,
            reviewCount: 12,
          ),
        ],
      );
}

List<int> _weeksAll() => List<int>.generate(16, (int i) => i + 1);

PkCourseDetail _classDetail(
  String code, {
  int day = 1,
  List<int> sections = const <int>[1, 2],
  String room = 'A101',
  String teacher = '张老师',
}) {
  return PkCourseDetail(
    arrangementInfo: <PkArrangement>[
      PkArrangement(
        arrangementText: '1-16周 周$day ${sections.first}-${sections.last}节 $room',
        occupyDay: day,
        occupyTime: List<int>.from(sections),
        occupyWeek: _weeksAll(),
        occupyRoom: room,
        teacherAndCode: '$teacher(T001)',
      ),
    ],
    campus: '四平',
    code: code,
    status: 0,
    teachers: <PkTeacher>[PkTeacher(teacherName: teacher, teacherCode: 'T001')],
    teachingLanguage: '',
  );
}

Future<void> _pumpSchedule(
  WidgetTester tester, {
  required Size size,
  FoldableLayoutMetrics? metrics,
  Brightness brightness = Brightness.light,
  bool withConflict = false,
  PkReviewBrief? reviewBrief,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  SharedPreferences.setMockInitialValues(<String, Object>{
    ScheduleStorageKeys.majorSelected: jsonEncode(const <String, dynamic>{
      'grade': 2025,
      'major': 'm1',
      'calendarId': 119,
    }),
  });
  final ScheduleStoreNotifier notifier = ScheduleStoreNotifier();
  await notifier.ready;
  notifier.selectClass(
    _classDetail('110001.01', day: 1, sections: const <int>[1, 2], room: 'A101'),
    '高等数学',
  );
  if (withConflict) {
    notifier.selectClass(
      _classDetail(
        '220002.01',
        day: 1,
        sections: const <int>[1, 2],
        room: 'B202',
        teacher: '李老师',
      ),
      '线性代数',
    );
  }
  await notifier.flush;

  final _MemoryTokenStorage storage = _MemoryTokenStorage();
  final GfApiClient client = GfApiClient(
    dio: Dio(),
    tokenStorage: storage,
    baseUrl: 'http://fake.local',
  );
  final _FakePkRepository repo = _FakePkRepository(
    client,
    reviewBrief: reviewBrief,
  );

  final GoRouter router = GoRouter(
    initialLocation: '/schedule',
    routes: <RouteBase>[
      GoRoute(
        path: '/schedule',
        builder: (BuildContext context, GoRouterState state) =>
            const RepaintBoundary(
              key: ValueKey('schedule-surface'),
              child: SchedulePage(),
            ),
      ),
      GoRoute(
        path: '/courses/:id',
        builder: (BuildContext context, GoRouterState state) => Scaffold(
          body: Center(child: Text('course:${state.pathParameters['id']}')),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        tokenStorageProvider.overrideWithValue(storage),
        apiClientProvider.overrideWithValue(client),
        pkRepositoryProvider.overrideWithValue(repo),
        scheduleStoreProvider.overrideWith((Ref ref) => notifier),
      ],
      child: MaterialApp.router(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: gfThemeData(brightness),
        routerConfig: router,
        builder: (BuildContext context, Widget? child) => FoldableLayoutScope(
          metrics: metrics ?? FoldableLayoutMetrics.resolve(size: size),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  Future<AppLocalizations> openCustomEvent(WidgetTester tester) async {
    const safe = FakeViewPadding(right: 84, bottom: 34);
    tester.view
      ..viewPadding = safe
      ..padding = safe;
    addTearDown(tester.view.reset);
    await _pumpSchedule(tester, size: const Size(678, 422));
    final labels = AppLocalizations.of(
      tester.element(find.byType(SchedulePage)),
    );
    await tester.tap(find.byTooltip(labels.scheduleAddCustomEvent));
    await tester.pumpAndSettle();
    return labels;
  }

  final sheet = find.byType(ScheduleCustomEventSheet);
  Finder inSheet(String text) =>
      find.descendant(of: sheet, matching: find.text(text));
  Future<void> pick(WidgetTester tester, Finder item) async {
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'custom event labels weekdays and keeps actions and touch targets in reach',
    (tester) async {
      final l = await openCustomEvent(tester);
      for (final item in [
        inSheet(l.scheduleDayMon),
        inSheet('1').first,
        inSheet('16'),
      ]) {
        final chip = find
            .ancestor(of: item, matching: find.byType(InkWell))
            .first;
        expect(tester.getSize(chip).shortestSide, greaterThanOrEqualTo(44));
      }
      // Keep a lone final period from wrapping to a line by itself.
      expect(
        tester.getCenter(inSheet('12').first).dy,
        tester.getCenter(inSheet('11').first).dy,
      );
      expect(inSheet(l.timetableBlockDays), findsOneWidget);
      expect(inSheet(l.commonCancel).hitTestable(), findsOneWidget);
      expect(inSheet(l.commonSave).hitTestable(), findsOneWidget);
      await pick(tester, inSheet('16'));
      expect(inSheet(l.commonSave).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('custom event cannot dismiss as saved with no weeks', (
    tester,
  ) async {
    final l = await openCustomEvent(tester);
    await pick(tester, inSheet('2').first);
    await pick(tester, inSheet('1').last);
    final button = find.ancestor(
      of: inSheet(l.commonSave),
      matching: find.byType(GfButton),
    );
    expect(tester.widget<GfButton>(button).onPressed, isNull);
    expect(sheet, findsOneWidget);
  });

  testWidgets('custom event previews and saves only selected weeks', (
    tester,
  ) async {
    final l = await openCustomEvent(tester);
    final store = ProviderScope.containerOf(
      tester.element(sheet),
      listen: false,
    ).read(scheduleStoreProvider.notifier);
    await pick(tester, inSheet(l.scheduleDayTue));
    await pick(tester, inSheet('2').first);
    await pick(tester, inSheet('3').last);
    expect(inSheet(l.timetableWeeksRange('1,3')), findsOneWidget);
    final button = find.ancestor(
      of: inSheet(l.commonSave),
      matching: find.byType(GfButton),
    );
    store.configurationSaving.value = true;
    await tester.pump();
    expect(tester.widget<GfButton>(button).onPressed, isNull);
    store.configurationSaving.value = false;
    await tester.pumpAndSettle();
    await pick(tester, inSheet(l.commonSave));
    expect(sheet, findsNothing);
    final event = store.activePlan.customEvents.single;
    expect(event.day, 2);
    expect(event.sections, [2]);
    expect(event.weeks, [1, 3]);
    expect(tester.takeException(), isNull);
  });

  for (final (size, insets) in [
    (
      const Size(874, 358),
      const FakeViewPadding(left: 62, right: 62, bottom: 20),
    ),
    (const Size(678, 422), const FakeViewPadding(right: 84, bottom: 34)),
    (const Size(466, 634), const FakeViewPadding(right: 84, bottom: 34)),
    (const Size(678, 422), const FakeViewPadding(left: 84, bottom: 34)),
  ]) {
    testWidgets(
      'compact planner clears actions and system insets on $size left=${insets.left}',
      (tester) async {
        tester.view.padding = insets;
        tester.view.viewPadding = insets;
        addTearDown(tester.view.reset);
        await _pumpSchedule(tester, size: size, withConflict: true);
        final page = find.byType(SchedulePage);
        final list = find
            .descendant(of: page, matching: find.byType(ListView))
            .first;
        final actions = find.byKey(ScheduleFloatingStatusBar.barKey);
        final body = tester.getRect(list);
        final labels = AppLocalizations.of(tester.element(page));
        final short = size.height < 500;
        if (short) {
          await tester.tap(find.text(labels.scheduleFilters));
          await tester.pumpAndSettle();
          final candidates = find.byWidgetPredicate(
            (w) => w is GfButton && w.label == labels.scheduleCandidates,
          );
          expect(
            tester.getRect(candidates).bottom,
            lessThanOrEqualTo(body.bottom),
          );
          expect(actions, findsNothing);
          final conflict = find.byTooltip(
            RegExp(RegExp.escape(labels.scheduleConflictBadge)),
          );
          expect(conflict.hitTestable(), findsOneWidget);
          await tester.tap(conflict);
          await tester.pumpAndSettle();
          expect(candidates, findsNothing);
        } else {
          expect(body.bottom, lessThanOrEqualTo(tester.getRect(actions).top));
        }
        for (final frame in [body, if (!short) tester.getRect(actions)]) {
          expect(frame.left, greaterThanOrEqualTo(insets.left));
          expect(frame.right, lessThanOrEqualTo(size.width - insets.right));
        }
        expect(
          find.byTooltip(labels.scheduleAddCustomEvent).hitTestable(),
          findsOneWidget,
        );
        expect(
          find
              .byTooltip(
                short ? labels.scheduleExportPng : labels.scheduleExportCsv,
              )
              .hitTestable(),
          findsOneWidget,
        );
        tester.view.viewInsets = const FakeViewPadding(bottom: 193);
        await tester.pumpAndSettle();
        expect(actions, findsNothing);
        expect(
          find.byTooltip(labels.scheduleExportPng).hitTestable(),
          findsOneWidget,
        );
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.getRect(list), body);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final top in [82.0, 126.0]) {
    for (final filters in [true, false]) {
      testWidgets(
        'tabletop keeps ${filters ? "candidates" : "week picker"} below fold at $top',
        (tester) async {
          const size = Size(669, 951);
          const fold = Rect.fromLTRB(0, 455.5, 669, 495.5);
          final insets = FakeViewPadding(top: top, bottom: 34);
          tester.view.padding = insets;
          tester.view.viewPadding = insets;
          addTearDown(tester.view.reset);
          await _pumpSchedule(
            tester,
            size: size,
            metrics: FoldableLayoutMetrics.resolve(
              size: size,
              nativeWindow: GfNativeWindowSnapshot(
                size: size,
                safeArea: EdgeInsets.only(top: top, bottom: 34),
                divisionRects: const [fold],
              ),
            ),
          );
          final page = find.byType(SchedulePage);
          final labels = AppLocalizations.of(tester.element(page));
          await tester.tap(
            find.text(
              filters ? labels.scheduleFilters : labels.scheduleTabTimetable,
            ),
          );
          await tester.pumpAndSettle();
          final target = filters
              ? find.byWidgetPredicate(
                  (w) => w is GfButton && w.label == labels.scheduleCandidates,
                )
              : find.byType(GfDropdownButton<int?>);
          final action = tester.getRect(target);
          expect(action.top, greaterThanOrEqualTo(fold.bottom));
          final list = find
              .descendant(of: page, matching: find.byType(ListView))
              .first;
          final bar = find.byKey(ScheduleFloatingStatusBar.barKey);
          expect(action.bottom, lessThanOrEqualTo(tester.getRect(list).bottom));
          expect(
            tester.getRect(list).bottom,
            lessThanOrEqualTo(tester.getRect(bar).top),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'DuoInnerLandscape (951x669) renders 56/34.5/9.5 split with hard sticky weekday header and live inspector',
    (WidgetTester tester) async {
      await _pumpSchedule(
        tester,
        size: const Size(951, 669),
        withConflict: true,
      );

      // 1. Adaptive split view uses GfSplitPreset.schedule with 56% / 34.5% / 9.5% zones.
      final Finder splitFinder = find.byKey(SchedulePage.duoSplitKey);
      expect(splitFinder, findsOneWidget);
      final GfAdaptiveSplitView splitWidget = tester.widget<GfAdaptiveSplitView>(
        splitFinder,
      );
      expect(splitWidget.preset, GfSplitPreset.schedule);

      final Rect masterRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.masterPaneKey),
      );
      final Rect detailRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.detailPaneKey),
      );
      final Rect railRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.railSlotKey),
      );

      // Master ~56% (532.56dp), rail = 88dp (~9.3%), inspector content = detail - rail (~34.7%).
      expect(masterRect.width / 951.0, closeTo(0.56, 0.015));
      expect(railRect.width, closeTo(88.0, 0.5));
      expect((detailRect.width - railRect.width) / 951.0, closeTo(0.345, 0.015));

      // Right-rail Liquid Glass action corridor is present and compact floating bar is absent.
      expect(find.byKey(ScheduleSideActions.railActionsKey), findsOneWidget);
      expect(find.byKey(ScheduleFloatingStatusBar.barKey), findsNothing);
      final l10n = AppLocalizations.of(tester.element(splitFinder));
      expect(find.byTooltip(l10n.scheduleAddCustomEvent), findsOneWidget);
      expect(find.byTooltip(l10n.scheduleExportPng), findsOneWidget);

      // 2. Sticky weekday header uses GfScrollEdgeBlur(style: GfScrollEdgeStyle.hard).
      final Finder stickyHeaderFinder = find.byKey(
        ScheduleTimeGrid.stickyWeekdayHeaderKey,
      );
      expect(stickyHeaderFinder, findsOneWidget);
      final GfScrollEdgeBlur stickyBlur = tester.widget<GfScrollEdgeBlur>(
        stickyHeaderFinder,
      );
      expect(stickyBlur.style, GfScrollEdgeStyle.hard);
      expect(stickyBlur.edge, GfScrollEdgePosition.top);

      // 3. Inspector shows helpful empty prompt before selecting a course.
      expect(find.byKey(ScheduleInspectorPane.paneKey), findsOneWidget);
      expect(find.byKey(ScheduleInspectorPane.emptyPromptKey), findsOneWidget);
      expect(find.byKey(ScheduleInspectorPane.detailCardKey), findsNothing);

      // 4. Tapping a timetable course block updates the persistent inspector immediately
      // with course detail, rating/review brief, and PK conflict callout (no bottom sheet).
      await tester.tap(find.text('高等数学').first);
      await tester.pumpAndSettle();

      expect(find.byKey(ScheduleInspectorPane.detailCardKey), findsOneWidget);
      expect(find.byType(ScheduleCourseDetailSheet), findsNothing);
      expect(find.byType(ScheduleConflictCallout), findsOneWidget);
      expect(find.text('110001.01'), findsOneWidget);
      expect(find.textContaining('4.7'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('large text clears the division in schedule ($brightness)', (
      tester,
    ) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
        (_) async => null,
      );
      final metrics = setUpFoldedDuo(tester);
      await _pumpSchedule(
        tester,
        size: metrics.size,
        metrics: metrics,
        brightness: brightness,
      );
      final bar = tester.getRect(find.byKey(ScheduleFloatingStatusBar.barKey));
      expect(bar.right, lessThanOrEqualTo(duoDivision.left));
      // This opaque route must paint the unused pane as well. Otherwise the
      // platform surface shows through as a black block in light mode.
      final surface = find.byKey(const ValueKey('schedule-surface'));
      final colors = GfTheme.colorsOf(tester.element(surface));
      final box = tester.renderObject<RenderRepaintBoundary>(surface);
      final rgba = await tester.runAsync(() async {
        final image = await box.toImage();
        try {
          final pixels = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final offset = (image.width * 320 + 720) * 4;
          return pixels.getUint32(offset);
        } finally {
          image.dispose();
        }
      });
      final argb = colors.base100.toARGB32();
      expect(rgba, ((argb & 0xffffff) << 8) | 0xff);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'LargeTablet (1200x800) activates Duo schedule split in dark mode without errors',
    (WidgetTester tester) async {
      await _pumpSchedule(
        tester,
        size: const Size(1200, 800),
        brightness: Brightness.dark,
      );

      expect(find.byKey(SchedulePage.duoSplitKey), findsOneWidget);
      expect(
        find.byKey(ScheduleTimeGrid.stickyWeekdayHeaderKey),
        findsOneWidget,
      );
      expect(find.byKey(ScheduleInspectorPane.emptyPromptKey), findsOneWidget);

      await tester.tap(find.text('高等数学').first);
      await tester.pumpAndSettle();
      expect(find.byKey(ScheduleInspectorPane.detailCardKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (String label, Size size, Brightness brightness) in <(String, Size, Brightness)>[
    ('CompactSlab light', const Size(390, 844), Brightness.light),
    ('DuoCover dark', const Size(466, 678), Brightness.dark),
    ('DuoInnerPortrait light', const Size(669, 951), Brightness.light),
  ]) {
    testWidgets(
      '$label uses compact timetable + Liquid Glass bottom sheet inspector on course tap',
      (WidgetTester tester) async {
        await _pumpSchedule(
          tester,
          size: size,
          brightness: brightness,
        );

        expect(find.byKey(SchedulePage.duoSplitKey), findsNothing);
        expect(find.byKey(ScheduleFloatingStatusBar.barKey), findsOneWidget);

        // Switch to the compact timetable tab ('方案预览').
        final AppLocalizations l10n = AppLocalizations.of(
          tester.element(find.byType(SchedulePage)),
        );
        expect(find.byTooltip(l10n.scheduleAddCustomEvent), findsOneWidget);
        expect(find.byTooltip(l10n.scheduleExportCsv), findsOneWidget);
        expect(find.byTooltip(l10n.scheduleExportPng), findsNothing);
        await tester.tap(find.text(l10n.scheduleTabTimetable));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('高等数学').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('高等数学').first);
        await tester.pumpAndSettle();

        expect(find.byType(ScheduleCourseDetailSheet), findsOneWidget);
        expect(find.text('110001.01'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
