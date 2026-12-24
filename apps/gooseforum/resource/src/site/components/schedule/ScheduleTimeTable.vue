<script setup lang="ts">
// 课表网格（v2：周次视图 + 容忍式冲突标注 + 自定义占位 + 导出图片）。
// - calendarId>=120 新制为 11 行；同列节次区间聚类（相交/包含/部分重叠同格渲染），
//   单块 rowspan 只吞自己簇覆盖的行——部分重叠的冲突课必须同格可见。
// - 周次视图：weekView.week 为 null → 全部周次；指定周 → 按 occupyWeek 过滤
//   后显示（聚类按过滤后集合重算）。
// - 同格多课（单双周同位共存 / 容忍式冲突）竖向堆叠渲染，每块显示
//   课名+周次（单双周可辨）；周次无交集不判冲突（weeksOverlap 判据）。
// - 冲突标注：deriveConflicts 统一判据（同天+同节+周次交集），⚠ 角标。
// - 自定义占位（custom: 伪课号）渲染为灰块，不进课程详情；导出 PNG（html-to-image）。
// - 选好学期后网格始终可见（空表也可点空格加课/占位），空态只用一行提示，不替换网格。
// - 没有上课时间的教学班（研究生课程常见）列在「时间待定」条中，仍计入学分。
// - 视口适配：网格按「视口高 − 站点头 − 面板自身表头工具条」压缩行高，滚到课表时整张表一屏可见；
//   左右并排布局下面板黏在站点头下方（由页面加 sticky 类），压到下限仍放不下时面板内纵向滚动。
import { computed, defineAsyncComponent, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import SectionHeader from '@/site/components/SectionHeader.vue'
import { useI18n } from 'vue-i18n'
import { AlertTriangle, BookOpen, CalendarCog, Clock, Download, Info, MapPin, User } from '@lucide/vue'
import { useFlashMessages } from '@/runtime/flash-message'
import SchedulePlanBadge from './SchedulePlanBadge.vue'
import ScheduleTimeGrid from './ScheduleTimeGrid.vue'
import { timetableCourseStyle } from '@/site/utils/timetableCourseStyle'
import EmptyState from '@/site/components/EmptyState.vue'
import SiteSelect from '@/site/components/SiteSelect.vue'
import ScheduleModalLoading from '@/site/components/schedule/ScheduleModalLoading.vue'
import { COURSE_STATUS, useScheduleStore } from '@/site/composables/useScheduleStore'
import {
  formatWeekDateRange,
  formatWeeksText,
  MAX_WEEK,
} from '@/site/utils/pkArrange'
import { conflictBaseOf, deriveConflicts, CUSTOM_EVENT_CODE_PREFIX, type PkConflictItem } from '@/site/utils/pkConflict'
import { sectionTimesFor } from '@/site/utils/sectionTimes'
import {
  buildTimetableGrid,
  formatDisplayWeeks as formatDisplayWeeksWith,
  teacherName as courseTeacherName,
} from '@/site/utils/timetableGrid'
import type { PkCourseOnTable } from '@/site/types/pk'

const ScheduleExportDialog = defineAsyncComponent({
  loader: () => import('@/site/components/schedule/ScheduleExportDialog.vue'),
  loadingComponent: ScheduleModalLoading,
  delay: 150,
})

const { t } = useI18n()
const store = useScheduleStore()
const { push: flash } = useFlashMessages()

/** 「全部周次」下拉哨兵值（reka-ui SelectItem 不允许空字符串 value）。 */
const WEEK_ALL = 'all'

const cellCourses = ref<PkCourseOnTable[][][]>([])
const cellSpans = ref<number[][]>([])
const occupiedGrid = ref<boolean[][]>([])

const emit = defineEmits<{
  openDetail: [course: PkCourseOnTable]
  cellClick: [day: number, section: number]
  customize: []
  openCourse: [courseCode: string]
}>()

// ---- 移动端长按检测 ----
const isMobile = ref(false)
let pressTimer: ReturnType<typeof setTimeout> | undefined
let pressStartX = 0
let pressStartY = 0

function onPressStart(course: PkCourseOnTable, event: Event) {
  if (!isMobile.value) return
  onPressCancel()
  const pointer = (event as TouchEvent).touches?.[0] ?? (event as MouseEvent)
  pressStartX = Number(pointer?.clientX ?? 0)
  pressStartY = Number(pointer?.clientY ?? 0)
  pressTimer = setTimeout(() => {
    pressTimer = undefined
    openCourseDetail(course)
  }, 420)
}

function onPressMove(event: Event) {
  if (!isMobile.value || !pressTimer) return
  const pointer = (event as TouchEvent).touches?.[0]
  if (!pointer) return
  const dx = Math.abs(Number(pointer.clientX) - pressStartX)
  const dy = Math.abs(Number(pointer.clientY) - pressStartY)
  if (dx > 10 || dy > 10) onPressCancel()
}

function onPressCancel() {
  if (pressTimer) clearTimeout(pressTimer)
  pressTimer = undefined
}

function setupMobileDetection() {
  const query = window.matchMedia('(max-width: 767px)')
  const apply = () => {
    isMobile.value = query.matches
  }
  apply()
  query.addEventListener('change', apply)
  return () => query.removeEventListener('change', apply)
}

// ---- 视口适配 ----
/** 课表与视口上下边缘的留白（px）。 */
const VIEWPORT_GAP = 12
const panelRef = ref<HTMLElement | null>(null)
const gridWrapRef = ref<HTMLElement | null>(null)
const fitHeight = ref<number | undefined>()
const stickyTop = ref(72)
let fitFrame = 0

function updateFit() {
  const panel = panelRef.value
  const wrap = gridWrapRef.value
  if (!panel || !wrap) return
  const header = document.querySelector<HTMLElement>('[data-app-header]')
  stickyTop.value = Math.round((header?.getBoundingClientRect().height ?? 0) + VIEWPORT_GAP)
  // 网格上方的表头、工具条与「时间待定」条不随行高变化，单独扣除；末尾 2px 为面板边框。
  const chrome = wrap.getBoundingClientRect().top - panel.getBoundingClientRect().top
  fitHeight.value = Math.max(0, Math.floor(window.innerHeight - stickyTop.value - VIEWPORT_GAP - chrome - 2))
}

function scheduleFit() {
  cancelAnimationFrame(fitFrame)
  fitFrame = requestAnimationFrame(updateFit)
}

// ---- 学期日期与周次定位 ----

/** 当前学期的起止日期（store.calendars 匹配 calendarId；无数据为 null）。 */
const activeCalendar = computed(
  () => store.state.calendars.find((cal) => cal.calendarId === store.state.majorSelected.calendarId) ?? null,
)

/** 周次下拉选项：全部周次（哨兵 all，reka-ui SelectItem 禁空串 value）+ 第 1..16 周。 */
const weekOptions = computed(() => [
  { value: WEEK_ALL, label: t('schedule.weekAll') },
  ...Array.from({ length: MAX_WEEK }, (_, i) => ({
    value: String(i + 1),
    label: t('schedule.weekN', { n: i + 1 }),
  })),
])

const weekValue = computed({
  get: () => (store.state.weekView.week === null ? WEEK_ALL : String(store.state.weekView.week)),
  set: (value: string) => {
    store.setWeekView({ week: value === WEEK_ALL ? null : Number(value), useCurrent: false })
  },
})

const previewDateText = computed(() => formatWeekDateRange(activeCalendar.value, store.state.weekView.week))

// ---- 冲突派生（与占用表同判据）----
const conflicts = computed(() => deriveConflicts(store.state.occupied))

/** 课程块是否冲突（conflictBaseOf 归一：custom 原样、真实课号取基础课号，兼容无点班号）。 */
function isConflicted(course: PkCourseOnTable): boolean {
  return (conflicts.value.get(conflictBaseOf(course.code))?.length ?? 0) > 0
}

// ---- 课程块渲染（v2：结构化字段分层，不再从 showText 反解）----

function isCustomEvent(course: PkCourseOnTable): boolean {
  return course.code.startsWith(CUSTOM_EVENT_CODE_PREFIX)
}


function teacherName(course: PkCourseOnTable): string {
  return courseTeacherName(course)
}

/** 课程学分（从已加课程列表中匹配）。 */
function creditOfCourse(course: PkCourseOnTable): number | null {
  const base = conflictBaseOf(course.code)
  const staged = store.state.commonLists.stagedCourses.find((c) => c.courseCode === base)
  return staged?.credit ?? null
}

/** 该课程的时间冲突条目。 */
function courseConflictItems(course: PkCourseOnTable): PkConflictItem[] {
  return conflicts.value.get(conflictBaseOf(course.code)) ?? []
}

/** 节次区间文本（"第 3-4 节"）。 */
function sectionSpanText(sections: number[]): string {
  if (!sections || sections.length === 0) return ''
  const span = sections.length === 1 ? `${sections[0]}` : `${sections[0]}-${sections[sections.length - 1]}`
  return t('schedule.sectionsN', { range: span })
}

/** 周次格式精简（共享实现见 timetableGrid，如单周 1-15 → "1-15周(单周)"）。 */
function formatDisplayWeeks(weeks: readonly number[] | undefined): string {
  return formatDisplayWeeksWith(weeks, t)
}

/** 周次节次教室行（回退/辅助文本）。 */
function courseSubline(course: PkCourseOnTable): string {
  const parts: string[] = []
  const weeks = formatWeeksText(course.occupyWeek)
  if (weeks) parts.push(t('schedule.weeksN', { range: weeks }))
  const sections = course.occupyTime
  if (sections.length > 0) {
    const span = sections.length === 1 ? `${sections[0]}` : `${sections[0]}-${sections[sections.length - 1]}`
    parts.push(t('schedule.sectionsN', { range: span }))
  }
  if (course.occupyRoom) parts.push(course.occupyRoom)
  if (parts.length > 0) return parts.join(' ')
  return course.arrangementText || course.showText
}

// ---- 桌面端课程块浮动预览微卡片 ----
const hoveredCourse = ref<PkCourseOnTable | null>(null)
const hoverCardPos = ref<{ top: number; left: number } | null>(null)
let hoverTimer: ReturnType<typeof setTimeout> | undefined

function onCourseMouseEnter(course: PkCourseOnTable, event: MouseEvent) {
  if (isMobile.value) return
  if (hoverTimer) clearTimeout(hoverTimer)
  const target = event.currentTarget as HTMLElement | null
  if (!target) return
  const rect = target.getBoundingClientRect()
  // 计算卡片位置：默认显示在右侧，若超出视口则显示在左侧
  const cardWidth = 270
  let left = rect.right + 10
  if (typeof window !== 'undefined' && left + cardWidth > window.innerWidth - 16) {
    left = Math.max(16, rect.left - cardWidth - 10)
  }
  let top = rect.top
  if (typeof window !== 'undefined' && top + 280 > window.innerHeight - 16) {
    top = Math.max(16, window.innerHeight - 296)
  }
  hoverCardPos.value = { top, left }
  hoverTimer = setTimeout(() => {
    hoveredCourse.value = course
  }, 120)
}

function onCourseMouseLeave() {
  if (hoverTimer) clearTimeout(hoverTimer)
  hoverTimer = undefined
  hoveredCourse.value = null
  hoverCardPos.value = null
}

const hoverCardStyle = computed(() => {
  if (!hoverCardPos.value) return {}
  return {
    top: `${hoverCardPos.value.top}px`,
    left: `${hoverCardPos.value.left}px`,
  }
})

/** 课程无障碍描述（屏幕阅读器等辅助技术可用；杜绝原生 title 属性，避免触发浏览器黑色原生 tooltip 遮盖浮动预览面板）。 */
function courseAriaLabel(course: PkCourseOnTable): string {
  const parts: string[] = [course.courseName || course.code]
  if (course.code && !isCustomEvent(course)) parts.push(`(${course.code})`)
  if (course.occupyRoom) parts.push(t('schedule.ariaRoom', { value: course.occupyRoom }))
  if (teacherName(course)) parts.push(t('schedule.teacherWith', { value: teacherName(course) }))
  const weeks = formatDisplayWeeks(course.occupyWeek)
  if (weeks) parts.push(t('schedule.ariaWeeks', { value: weeks }))
  const sections = sectionSpanText(course.occupyTime)
  if (sections) parts.push(t('schedule.ariaSections', { value: sections }))
  if (isConflicted(course)) parts.push(`[${t('schedule.conflictBadge')}]`)
  return parts.join(' ')
}

// ---- 网格渲染（对齐上游 updateTimeTable；单周模式按过滤后集合重算）----

/** 周次过滤后的课表行（week=null 全量；指定周按 occupyWeek 命中）。 */
function filteredCourses(): PkCourseOnTable[] {
  const week = store.state.weekView.week
  const all = store.state.timeTableData
  if (week === null) return all
  return all.filter((course) => (course.occupyWeek ?? []).includes(week))
}

function updateTimeTable() {
  const grid = buildTimetableGrid(filteredCourses(), store.readTimeTableRows())
  cellCourses.value = grid.cellCourses
  cellSpans.value = grid.cellSpans
  occupiedGrid.value = grid.occupiedGrid
}

// 按整个方案判断，保证切到无课的一周时仍能通过表头切换周次。
const hasSchedule = computed(() => store.state.timeTableData.length > 0)

/** 学期（本科另需年级与专业）已选好：此后网格始终显示。 */
const contextReady = computed(() => store.isMajorSelected())

const emptyGridHint = computed(() =>
  store.isGraduate() ? t('schedule.emptyGridHintGraduate') : t('schedule.emptyGridHint'),
)

/** 已加入但没有上课时间的教学班（研究生课程常见），课表下方单列。 */
const unscheduledClasses = computed(() => {
  const items: { courseCode: string; code: string; name: string }[] = []
  for (const course of store.state.commonLists.stagedCourses) {
    for (const detail of course.courseDetail) {
      if (detail.status !== COURSE_STATUS.STAGED && detail.status !== COURSE_STATUS.SELECTED) continue
      if (detail.arrangementInfo.length > 0) continue
      items.push({ courseCode: course.courseCode, code: detail.code, name: course.courseNameReserved || course.courseName })
    }
  }
  return items
})

const sectionTimes = computed(() => sectionTimesFor(store.readTimeTableRows(), store.state.sectionTimeOverrides))

/** 该格在当前周次视图下是否已被占用（单周模式按周过滤，空格可点选加课）。 */
function cellOccupiedForView(dayIndex: number, rowIndex: number): boolean {
  const items = store.state.occupied?.[rowIndex]?.[dayIndex] ?? []
  const week = store.state.weekView.week
  if (week === null) return items.length > 0
  return items.some((item) => (item.occupyWeek ?? []).includes(week))
}

function canPickCell(dayIndex: number, rowIndex: number): boolean {
  return contextReady.value && !cellOccupiedForView(dayIndex, rowIndex)
}

function handleCellClick(dayIndex: number, rowIndex: number) {
  if (!canPickCell(dayIndex, rowIndex)) return
  emit('cellClick', dayIndex + 1, rowIndex + 1)
}

/** 课程块激活（点击/长按/回车）：custom 占位不进课程详情（避免伪课号触发课评请求）。 */
function openCourseDetail(course: PkCourseOnTable) {
  if (isCustomEvent(course)) return
  emit('openDetail', course)
}

// ---- 导出图片与排版元数据（html-to-image）----

const activePlan = computed(() =>
  store.state.plans.find((p) => p.id === store.state.activePlanId),
)

const activePlanName = computed(
  () => activePlan.value?.name || t('schedule.planDefaultName', { n: 1 }),
)

const majorDisplayName = computed(() => {
  const sel = store.state.majorSelected
  return sel.majorName || sel.major || ''
})

const weekViewLabel = computed(() => {
  if (store.state.weekView.week === null) return t('schedule.weekAll')
  return t('schedule.weekN', { n: store.state.weekView.week })
})

const exportTitleParts = computed(() => [
  activeCalendar.value?.calendarName || t('schedule.timetable'),
  majorDisplayName.value || t('schedule.unselectedMajor'),
])

const previewSummaryText = computed(() => {
  const stats = store.stats()
  return t('schedule.courseCountAndCredits', { count: stats.courseCount, credits: stats.totalCredit })
})

const exportAcademicText = computed(() => {
  const [term, major] = exportTitleParts.value
  if (store.isGraduate()) return `${term} · ${t('schedule.audienceGraduate')}`
  const { grade } = store.state.majorSelected
  // 部分校历返回的专业名未包含年级，导出时仅为这类名称补上年级。
  const prefix = grade && majorDisplayName.value && !major.startsWith(String(grade)) ? `${grade} ` : ''
  return `${term} · ${prefix}${major}`
})

const showExportDialog = ref(false)

// 冲突已在课表上标出，导出预览本身就是「先看再存」，因此只提示、不拦截。
function handleExportClick() {
  const conflictCount = store.stats().conflictCount
  if (conflictCount > 0) flash(t('schedule.exportConflictWarningDesc', { count: conflictCount }), 'warning')
  showExportDialog.value = true
}

watch(
  () => [store.state.timeTableData, store.state.weekView.week, store.state.majorSelected.calendarId],
  () => updateTimeTable(),
  { deep: true, immediate: true },
)

let cleanupMobile: (() => void) | undefined
let fitObserver: ResizeObserver | undefined
onMounted(() => {
  if (typeof window !== 'undefined') {
    cleanupMobile = setupMobileDetection()
    updateFit()
    window.addEventListener('resize', scheduleFit)
    // 工具条换行、「时间待定」条出现等会改变网格上方的高度；结果只取决于这些与视口，不会反复触发。
    if (typeof ResizeObserver !== 'undefined' && panelRef.value) {
      fitObserver = new ResizeObserver(scheduleFit)
      fitObserver.observe(panelRef.value)
    }
  }
})
onBeforeUnmount(() => {
  cleanupMobile?.()
  onPressCancel()
  window.removeEventListener('resize', scheduleFit)
  fitObserver?.disconnect()
  cancelAnimationFrame(fitFrame)
})
</script>

<template>
  <div
    ref="panelRef"
    class="gf-panel flex min-h-0 min-w-0 flex-col rounded-2xl border border-line/70"
    :style="{ '--schedule-sticky-top': `${stickyTop}px` }"
    data-testid="schedule-timetable-panel"
  >
    <SectionHeader :title="t('schedule.previewTitle')" class="@container/preview min-h-12 flex-wrap gap-y-1 py-1.5! [&_h2]:text-base">
      <template v-if="hasSchedule" #badge>
        <SchedulePlanBadge
          :name="activePlanName"
          :title="activePlanName"
          class="max-w-20 @min-[28rem]/preview:max-w-36"
        />
      </template>
      <template #actions>
        <div class="flex items-center gap-1.5 @min-[25rem]/preview:gap-2">
          <button
            type="button"
            class="gf-button gf-button-sm gf-button-outline transition-transform active:scale-[0.96] px-1.5 @min-[20rem]/preview:px-2.5 @min-[25rem]/preview:px-3"
            @click="emit('customize')"
          >
            <CalendarCog class="h-3.5 w-3.5" />
            <span class="@min-[25rem]/preview:hidden">{{ t('schedule.customizeShort') }}</span>
            <span class="hidden @min-[25rem]/preview:inline">{{ t('schedule.customize') }}</span>
          </button>
          <button
            type="button"
            class="gf-button gf-button-sm gf-button-outline transition-transform active:scale-[0.96] px-1.5 @min-[20rem]/preview:px-2.5 @min-[25rem]/preview:px-3"
            @click="handleExportClick"
          >
            <Download class="h-3.5 w-3.5" />
            <span class="@min-[25rem]/preview:hidden">{{ t('schedule.export') }}</span>
            <span class="hidden @min-[25rem]/preview:inline">{{ t('schedule.exportImage') }}</span>
          </button>
        </div>
      </template>
    </SectionHeader>

    <!-- 工具条：左侧本方案摘要（或空表提示），右侧周次与日期。学期与专业已在配置区展示，不再重复。 -->
    <div
      v-if="contextReady || hasSchedule"
      class="flex flex-wrap items-center justify-between gap-x-3 gap-y-1.5 border-b border-line/60 px-4 py-2 sm:px-5"
    >
      <p v-if="hasSchedule" class="text-xs font-medium tabular-nums text-base-content/70">
        {{ previewSummaryText }}
      </p>
      <p v-else class="min-w-0 flex-1 text-xs text-pretty text-base-content/65" data-testid="schedule-empty-grid-hint">
        {{ emptyGridHint }}
      </p>
      <div v-if="hasSchedule" class="flex items-center gap-2 text-xs">
        <p v-if="previewDateText" class="whitespace-nowrap text-base-content/60 tabular-nums" aria-live="polite">
          {{ previewDateText }}
        </p>
        <span class="sr-only">{{ t('schedule.weekView') }}</span>
        <div class="w-24">
          <SiteSelect
            v-model="weekValue"
            :options="weekOptions"
            :label="t('schedule.weekView')"
            class="h-8 gap-1 rounded-lg px-2 text-xs"
          />
        </div>
      </div>
      <p v-if="isMobile && hasSchedule" class="flex w-full items-center gap-1.5 text-xs text-base-content/60">
        <Info class="h-3 w-3 shrink-0" aria-hidden="true" />
        {{ t('schedule.longPressHint') }}
      </p>
    </div>

    <!-- 时间待定：已加入但没有上课时间的教学班，点击打开选班弹窗。 -->
    <div
      v-if="unscheduledClasses.length"
      class="flex flex-wrap items-center gap-1.5 border-b border-line/60 px-4 py-2 text-xs sm:px-5"
      data-testid="schedule-unscheduled"
    >
      <span class="font-semibold text-base-content/75">{{ t('schedule.unscheduledTitle') }}</span>
      <button
        v-for="item in unscheduledClasses"
        :key="item.code"
        type="button"
        class="max-w-full truncate rounded-md border px-1.5 py-0.5 font-medium focus-visible:outline-2 focus-visible:outline-primary"
        :style="timetableCourseStyle(item.code)"
        @click="emit('openCourse', item.courseCode)"
      >
        {{ item.name }}
      </button>
      <span class="text-base-content/55">{{ t('schedule.unscheduledHint') }}</span>
    </div>

    <div ref="gridWrapRef" class="min-h-0 flex-1 overflow-auto overscroll-contain rounded-b-2xl">
      <EmptyState
        v-if="!contextReady && !hasSchedule"
        class="py-10 lg:h-full"
        :icon="BookOpen"
        :title="store.isGraduate() ? t('schedule.selectCalendarFirst') : t('schedule.selectMajorFirst')"
      />
      <ScheduleTimeGrid
        v-else
        :grid="{ cellCourses, cellSpans, occupiedGrid }"
        :section-times="sectionTimes"
        :is-mobile="isMobile"
        :fit-height="fitHeight"
        :can-pick-cell="canPickCell"
        :calendar-id="store.state.majorSelected.calendarId"
        :is-conflicted="isConflicted"
        :course-label="courseAriaLabel"
        :empty-cell-label="store.isGraduate() ? t('schedule.emptyCellGraduate') : t('schedule.emptyCell')"
        @cell-click="handleCellClick"
        @open-detail="openCourseDetail"
        @press-start="onPressStart"
        @press-move="onPressMove"
        @press-cancel="onPressCancel"
        @course-enter="onCourseMouseEnter"
        @course-leave="onCourseMouseLeave"
      />
    </div>

    <!-- 桌面端即时浮动微卡片（无缝全局浮层） -->
    <Transition
      enter-active-class="transition duration-150 ease-out"
      enter-from-class="opacity-0 scale-95"
      enter-to-class="opacity-100 scale-100"
      leave-active-class="transition duration-100 ease-in"
      leave-from-class="opacity-100 scale-100"
      leave-to-class="opacity-0 scale-95"
    >
      <div
        v-if="hoveredCourse && !isMobile && hoverCardPos"
        class="pointer-events-none fixed z-[2200] w-[270px] rounded-2xl border border-line/80 bg-base-100/98 p-3.5 shadow-2xl backdrop-blur-xl outline-none text-xs text-base-content"
        :style="hoverCardStyle"
      >
        <div class="space-y-2.5">
          <!-- 头部：完整课名、代码与学分 -->
          <div class="flex items-start justify-between gap-2 border-b border-line/50 pb-2">
            <div class="min-w-0">
              <h4 class="font-bold text-sm text-base-content leading-snug">
                {{ hoveredCourse.courseName || hoveredCourse.code }}
              </h4>
              <div
                v-if="!isCustomEvent(hoveredCourse)"
                class="mt-0.5 flex items-center gap-1.5 text-[11px] text-base-content/60 font-mono"
              >
                <span>{{ hoveredCourse.code }}</span>
                <span v-if="creditOfCourse(hoveredCourse)">· {{ t('schedule.credit', { credit: creditOfCourse(hoveredCourse) }) }}</span>
              </div>
            </div>
            <span
              v-if="isConflicted(hoveredCourse)"
              class="gf-badge gf-badge-error shrink-0"
            >
              {{ t('schedule.conflictBadge') }}
            </span>
          </div>

          <!-- 核心参数列表 -->
          <div class="space-y-1.5 text-[11px] text-base-content/85">
            <div v-if="hoveredCourse.occupyRoom" class="flex items-center gap-2">
              <MapPin class="h-3.5 w-3.5 shrink-0 text-primary" />
              <span class="font-medium text-base-content">{{ hoveredCourse.occupyRoom }}</span>
            </div>

            <div v-if="teacherName(hoveredCourse)" class="flex items-start gap-2">
              <User class="h-3.5 w-3.5 shrink-0 text-primary mt-0.5" />
              <span class="leading-relaxed">{{ teacherName(hoveredCourse) }}</span>
            </div>

            <div class="flex items-start gap-2">
              <Clock class="h-3.5 w-3.5 shrink-0 text-primary mt-0.5" />
              <div class="leading-relaxed">
                <div>{{ formatDisplayWeeks(hoveredCourse.occupyWeek) }}</div>
                <div v-if="sectionSpanText(hoveredCourse.occupyTime)" class="text-[10px] text-base-content/60">
                  {{ sectionSpanText(hoveredCourse.occupyTime) }}
                </div>
              </div>
            </div>
          </div>

          <!-- 冲突提示区 -->
          <div
            v-if="isConflicted(hoveredCourse) && courseConflictItems(hoveredCourse).length > 0"
            class="rounded-xl border border-error/30 bg-error/10 p-2 text-[10.5px] text-error"
          >
            <div class="font-bold mb-0.5 flex items-center gap-1">
              <AlertTriangle class="h-3 w-3" />
              <span>{{ t('schedule.cardConflictHint') }}</span>
            </div>
            <div class="text-[10px] leading-tight opacity-90">
              {{ courseConflictItems(hoveredCourse).map((c) => c.courseName).join('、') }}
            </div>
          </div>

          <!-- 交互引导：自定义占位不进入课程详情，不展示误导性的课评/替换提示 -->
          <div
            v-if="!isCustomEvent(hoveredCourse)"
            class="pt-1 text-[10px] text-base-content/50 flex items-center justify-between border-t border-line/40"
          >
            <span>{{ t('schedule.cardClickHint') }}</span>
          </div>
        </div>
      </div>
    </Transition>

    <!-- 独立高清课表导出生成器弹窗 -->
    <ScheduleExportDialog
      v-if="showExportDialog"
      :open="showExportDialog"
      :cell-courses="cellCourses"
      :cell-spans="cellSpans"
      :occupied-grid="occupiedGrid"
      :active-calendar="activeCalendar"
      :active-plan-name="activePlanName"
      :week-view-label="weekViewLabel"
      :academic-text="exportAcademicText"
      :export-summary-text="previewSummaryText"
      :date-range="previewDateText"
      @close="showExportDialog = false"
    />
  </div>
</template>
