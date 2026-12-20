<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { AlertTriangle, MapPin, Plus, User } from '@lucide/vue'
import { getRowSection } from '@/site/utils/timetable'
import { CUSTOM_EVENT_CODE_PREFIX } from '@/site/utils/pkConflict'
import { formatWeeksText } from '@/site/utils/pkArrange'
import { timetableCourseStyle } from '@/site/utils/timetableCourseStyle'
import { cardMinHeightFor, compactTeacherName as compactTeachers, computeRowHeights, dayPartLabelForRow, fitRowMetrics, formatDisplayWeeks as displayWeeks, interactiveRowMetrics, teacherName, weekParityLabel, type GridLayout } from '@/site/utils/timetableGrid'
import type { PkCourseOnTable } from '@/site/types/pk'
import type { SectionTime } from '@/site/utils/sectionTimes'

// No store, persistence or fetching here: official records stay in page memory.
const props = withDefaults(defineProps<{
  grid: GridLayout
  sectionTimes: SectionTime[]
  isMobile: boolean
  interactive?: boolean
  calendarId?: number
  canPickCell?: (dayIndex: number, rowIndex: number) => boolean
  showCourseCodes?: boolean
  activeDay?: number
  isConflicted?: (course: PkCourseOnTable) => boolean
  courseLabel?: (course: PkCourseOnTable) => string
  emptyCellLabel?: string
  /** 整张表（含表头）可用的高度；给出时压缩行高以完整放下，不给则按自然行高。 */
  fitHeight?: number
}>(), { interactive: true, showCourseCodes: false, activeDay: 0, isConflicted: () => false })
const emit = defineEmits<{
  cellClick: [dayIndex: number, rowIndex: number]
  openDetail: [course: PkCourseOnTable]
  pressStart: [course: PkCourseOnTable, event: Event]
  pressMove: [event: Event]
  pressCancel: []
  courseEnter: [course: PkCourseOnTable, event: MouseEvent]
  courseLeave: []
}>()
const { t } = useI18n()
const WEEKDAY_KEYS = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'] as const
// 压缩下限：桌面 38px、移动 40px 仍能放下单节卡片的课名与教室两行。
const MIN_BASE_H = { desktop: 38, mobile: 40 }
const theadRef = ref<HTMLElement | null>(null)
const theadHeight = ref(40)
onMounted(() => { if (theadRef.value?.offsetHeight) theadHeight.value = theadRef.value.offsetHeight })
const rowMetrics = computed(() => {
  const base = interactiveRowMetrics(props.isMobile)
  if (!props.fitHeight) return base
  const minBaseH = props.isMobile ? MIN_BASE_H.mobile : MIN_BASE_H.desktop
  // 折叠边框每行约占 1px，一并从预算中扣除。
  const budget = props.fitHeight - theadHeight.value - props.grid.cellCourses.length
  return fitRowMetrics(props.grid, base, budget, minBaseH)
})
const computedRowHeights = computed(() => computeRowHeights(props.grid, rowMetrics.value))
// 与选课弹窗共用大节划分，悬停按大节提示，点击仍传入实际节次。
const hoveredSlot = ref<string | null>(null)
const gridRows = computed(() => props.grid.cellCourses.map((row, rowIndex) => {
  const section = getRowSection(rowIndex + 1, props.calendarId)
  return row.map((courses, dayIndex) => {
    const pickable = props.interactive && !courses.length && !props.grid.occupiedGrid[rowIndex][dayIndex]
      && (props.canPickCell?.(dayIndex, rowIndex) ?? true)
    return { courses, slot: pickable ? `${dayIndex}:${section}` : null }
  })
}))

function isCustomEvent(course: PkCourseOnTable) { return course.code.startsWith(CUSTOM_EVENT_CODE_PREFIX) }
function courseCardStyle(course: PkCourseOnTable) { return timetableCourseStyle(course.code || course.courseName || course.showText || 'course', isCustomEvent(course)) }
function courseAriaLabel(course: PkCourseOnTable) { return props.courseLabel?.(course) ?? [course.courseName, course.occupyRoom, teacherName(course), formatDisplayWeeks(course.occupyWeek)].filter(Boolean).join(' · ') }
function compactTeacherName(raw: string) { return compactTeachers(raw, 2) }
function formatDisplayWeeks(weeks: readonly number[] | undefined) { return displayWeeks(weeks, t) }
function weekParityBadge(weeks: readonly number[] | undefined) { return weekParityLabel(weeks, t) }
function sectionTimeText(index: number) { const item = props.sectionTimes[index]; return item ? `${item.start}-${item.end}` : '' }
function dayPartLabelAt(index: number) { return dayPartLabelForRow(index + 1, props.sectionTimes, t) }
function cardMinHeight(row: number, day: number, count: number) { return cardMinHeightFor(props.grid.cellSpans[row]?.[day] || 1, computedRowHeights.value, count, rowMetrics.value, row) }
</script>

<template>
  <table
    class="w-full border-collapse table-fixed"
    :class="isMobile ? 'min-w-[530px]' : 'min-w-[640px]'"
  >
    <!-- 表头单元格黏在滚动容器顶部：只有压到下限、面板内纵向滚动时才生效；不透明底色避免透出课程卡片。 -->
    <thead ref="theadRef">
      <tr class="h-9 md:h-10">
        <th class="schedule-grid-head w-[50px] border border-line/70 p-1 text-[11px] font-semibold text-base-content/70 sm:w-[60px] md:w-[86px] md:p-2 md:text-xs">
          {{ t('schedule.arrangement') }}
        </th>
        <th
          v-for="(day, dayIndex) in WEEKDAY_KEYS"
          :key="day"
          class="schedule-grid-head border border-line/70 p-1 text-[11px] font-semibold text-base-content/70 md:p-2 md:text-xs"
        >
          <span :class="activeDay === dayIndex + 1 ? 'text-primary' : ''">{{ t(`schedule.weekdays.${day}`) }}</span>
        </th>
      </tr>
    </thead>
    <tbody>
      <tr
        v-for="(row, index) in gridRows"
        :key="index"
        class="border-b border-line/70"
        :style="{ height: `${computedRowHeights[index]}px` }"
        :class="[index === grid.cellCourses.length - 1 ? 'bg-base-200/50' : index % 2 === 0 ? 'bg-base-100' : 'bg-base-200/30']"
      >
        <td
          class="h-px border border-line/70 px-0.5 py-0 text-center text-[11px] leading-tight font-semibold text-base-content/70 overflow-hidden md:px-2 md:text-xs"
        >
          <span v-if="dayPartLabelAt(index)" class="mb-0.5 block text-[10px] font-bold text-primary/80">
            {{ dayPartLabelAt(index) }}
          </span>
          {{ t('schedule.sectionLabel', { section: index + 1 }) }}
          <span v-if="sectionTimeText(index)" class="hidden md:block whitespace-nowrap text-[9px] font-normal text-base-content/45 tabular-nums">
            {{ sectionTimeText(index) }}
          </span>
          <div v-if="sectionTimes[index]" class="md:hidden mt-0.5 text-[8.5px] font-mono leading-[1.1] text-base-content/50 tabular-nums">
            <span class="block">{{ sectionTimes[index]?.start }}</span>
            <span class="block text-[8px] opacity-75">{{ sectionTimes[index]?.end }}</span>
          </div>
        </td>
        <template v-for="({ courses, slot }, dayIndex) in row" :key="dayIndex">
          <!-- rowspan 已占用的列槽不渲染 td，否则整行多出一列导致错位 -->
          <td
            v-if="!grid.occupiedGrid[index][dayIndex]"
            class="group/cell h-px border border-line/70 p-[2px] align-top text-left md:p-1"
            :rowspan="grid.cellSpans[index][dayIndex]"
            :class="[
              slot && 'cursor-pointer motion-safe:transition-colors motion-safe:duration-100 focus-visible:bg-primary/8 focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-primary/60',
              hoveredSlot && hoveredSlot === slot && 'bg-primary/8',
            ]"
            :tabindex="slot ? 0 : undefined"
            :role="slot ? 'button' : undefined"
            :aria-label="slot ? (emptyCellLabel ?? t('schedule.emptyCell')) : undefined"
            @pointerenter="hoveredSlot = $event.pointerType === 'mouse' ? slot : null"
            @pointerleave="hoveredSlot = null"
            @click="slot && emit('cellClick', dayIndex, index)"
            @keydown.enter.prevent="slot && emit('cellClick', dayIndex, index)"
            @keydown.space.prevent="slot && emit('cellClick', dayIndex, index)"
          >
            <!-- 空格可点：悬停/聚焦时显示「+」，提示这里能加课或占位。 -->
            <div
              v-if="slot"
              class="flex h-full items-center justify-center text-primary opacity-0 motion-safe:transition-opacity motion-safe:duration-100 group-hover/cell:opacity-70 group-focus-visible/cell:opacity-70"
              aria-hidden="true"
            >
              <Plus class="size-4" />
            </div>
            <!-- 行高由 computedRowHeights 决定，避免课程文字换行反过来撑高表格。 -->
            <div
              v-else-if="courses.length > 0"
              class="h-full w-full flex min-h-0 flex-col [contain:size]"
              :class="courses.length > 1 ? 'gap-1' : ''"
            >
              <div
                v-for="(course, courseIndex) in courses"
                :key="course.code + '_' + courseIndex"
                class="schedule-course-card relative flex min-h-0 min-w-0 flex-1 flex-col justify-between overflow-hidden rounded-xl border select-none text-left outline-none focus-visible:ring-2 focus-visible:ring-primary/60 focus-visible:ring-offset-1"
                :class="[
                  interactive ? 'cursor-pointer' : '',
                  isConflicted(course) && !isCustomEvent(course) ? 'is-conflicted' : '',
                  courses.length > 1 || grid.cellSpans[index][dayIndex] === 1
                    ? 'px-1 py-0.5 md:px-1.5 md:py-1'
                    : 'p-1 sm:px-1.5 md:p-2 md:py-1.5',
                ]"
                :style="[courseCardStyle(course), { minHeight: `${cardMinHeight(index, dayIndex, courses.length)}px` }]"
                :tabindex="interactive ? 0 : undefined"
                :role="interactive ? 'button' : 'group'"
                :aria-label="courseAriaLabel(course)"
                @click.stop="interactive && emit('openDetail', course)"
                @keydown.enter.stop.prevent="interactive && emit('openDetail', course)"
                @keydown.space.stop.prevent="interactive && emit('openDetail', course)"
                @touchstart.stop="interactive && emit('pressStart', course, $event)"
                @touchmove.stop="interactive && emit('pressMove', $event)"
                @touchend.stop="emit('pressCancel')"
                @touchcancel.stop="emit('pressCancel')"
                @mousedown.stop="interactive && emit('pressStart', course, $event)"
                @mouseup.stop="emit('pressCancel')"
                @mouseleave.stop="emit('pressCancel')"
                @mouseenter="interactive && emit('courseEnter', course, $event)"
                @mouseleave="emit('courseLeave')"
              >
                <!-- 紧凑/同格多课模式（span=1 或 courses.length > 1） -->
                <template v-if="courses.length > 1 || grid.cellSpans[index][dayIndex] === 1">
                  <div class="min-w-0 h-full flex-1 flex flex-col justify-between">
                    <div class="min-w-0">
                      <div class="min-w-0">
                        <span
                          class="flex min-w-0 items-center gap-0.5 font-semibold text-[10.5px] sm:text-[11px] leading-tight text-[var(--card-title)]"
                        >
                          <AlertTriangle v-if="isConflicted(course) && !isCustomEvent(course)" class="size-3 shrink-0 text-error" aria-hidden="true" />
                          <span class="truncate">{{ course.courseName || course.code }}</span>
                        </span>
                        <span
                          v-if="showCourseCodes && course.code && !isCustomEvent(course)"
                          class="hidden md:block font-mono text-[9px] leading-none opacity-60 tabular-nums truncate"
                        >
                          #{{ course.code }}
                        </span>
                      </div>
                    </div>

                    <div class="flex items-center justify-between gap-1 text-[9.5px] sm:text-[10px] min-w-0 leading-none">
                      <span
                        v-if="course.occupyRoom"
                        class="inline-flex items-center gap-0.5 sm:gap-1 min-w-0 font-medium text-[var(--card-title)] opacity-90"
                      >
                        <MapPin class="hidden md:inline-block h-2.5 w-2.5 shrink-0 opacity-60" />
                        <span class="break-all max-md:line-clamp-2 md:truncate">{{ course.occupyRoom }}</span>
                      </span>
                      <span
                        v-if="weekParityBadge(course.occupyWeek)"
                        class="shrink-0 rounded bg-[var(--card-badge-bg)] px-0.5 text-[8px] font-semibold text-[var(--card-sub)] sm:px-1 sm:text-[8.5px]"
                      >
                        {{ weekParityBadge(course.occupyWeek) }}
                      </span>
                      <span
                        v-else-if="formatWeeksText(course.occupyWeek)"
                        class="text-[8.5px] sm:text-[9px] opacity-70 tabular-nums truncate font-mono"
                      >
                        {{ formatWeeksText(course.occupyWeek) }}
                      </span>
                    </div>
                  </div>
                </template>

                <!-- 标准舒展模式（span >= 2 且单门课） -->
                <template v-else>
                  <div class="flex h-full min-h-0 w-full flex-col justify-between">
                    <!-- 顶部：不包裹短条 + 课名 + 课号 -->
                    <div class="min-w-0">
                      <h3
                        class="card-title font-semibold tracking-tight text-[11px] md:text-[12.5px] leading-tight line-clamp-2 break-all text-[var(--card-title)]"
                      >
                        <AlertTriangle v-if="isConflicted(course) && !isCustomEvent(course)" class="mr-0.5 inline size-3 align-[-1px] text-error md:size-3.5" aria-hidden="true" />{{ course.courseName || course.code }}
                      </h3>
                      <span
                        v-if="showCourseCodes && course.code && !isCustomEvent(course)"
                        class="hidden md:block mt-0.5 font-mono text-[9px] leading-none opacity-60 tabular-nums truncate"
                      >
                        #{{ course.code }}
                      </span>
                    </div>

                    <!-- 中部：教室（纯净教室名，移动端免除 MapPin 挤占空间，保证完整可读） -->
                    <div v-if="course.occupyRoom" class="my-auto min-w-0">
                      <div
                        class="flex items-center gap-1 md:gap-1.5 min-w-0 text-[10.5px] md:text-[11px] font-medium text-[var(--card-title)]"
                      >
                        <MapPin class="hidden md:inline-block h-3 w-3 shrink-0 opacity-60" />
                        <span class="break-all md:truncate leading-tight">{{ course.occupyRoom }}</span>
                      </div>
                    </div>

                    <!-- 底部：教师与周次（清爽层级排版，移动端免除 User 图标以完整呈现教师姓名） -->
                    <div class="min-w-0 space-y-0.5 text-[9.5px] sm:text-[10px] md:text-[10.5px] leading-tight text-[var(--card-sub)]">
                      <!-- 教师：精炼为首位+等，防多位教师炸裂撑满空间 -->
                      <div
                        v-if="teacherName(course) && !isCustomEvent(course)"
                        class="card-teacher flex items-center gap-1 md:gap-1.5 font-medium opacity-85"
                      >
                        <User class="hidden md:inline-block h-2.5 w-2.5 shrink-0 opacity-55" />
                        <span class="break-all md:truncate">{{ compactTeacherName(teacherName(course)) }}</span>
                      </div>

                      <!-- 周次：解析为 1-15周(单) 等优雅文本 -->
                      <div class="flex items-center gap-1 md:gap-1.5 text-[9px] sm:text-[9.5px] md:text-[10px] opacity-80">
                        <span
                          v-if="weekParityBadge(course.occupyWeek)"
                          class="shrink-0 rounded bg-[var(--card-badge-bg)] px-0.5 text-[8px] font-semibold md:px-1 md:text-[8.5px]"
                        >
                          {{ weekParityBadge(course.occupyWeek) }}
                        </span>
                        <span class="truncate font-mono tabular-nums">
                          {{ formatDisplayWeeks(course.occupyWeek) }}
                        </span>
                      </div>
                    </div>
                  </div>
                </template>
              </div>
            </div>
          </td>
        </template>
      </tr>
    </tbody>
  </table>
</template>

<style scoped>
/* 课表是高频点击区：只用底色变化做悬停/按下反馈，不做位移或缩放。 */
.schedule-course-card {
  transition-property: background-color, border-color;
  transition-duration: 120ms;
  transition-timing-function: ease-out;
}

@media (hover: hover) {
  .schedule-course-card[role="button"]:hover {
    background-color: var(--card-bg-hover, var(--card-bg)) !important;
  }
}

.schedule-course-card[role="button"]:active {
  background-color: var(--card-bg-hover, var(--card-bg)) !important;
}

.schedule-grid-head {
  position: sticky;
  top: 0;
  z-index: 2;
  background-color: color-mix(in oklab, var(--gf-color-base-200) 60%, var(--gf-color-base-100));
}

/* 卡片高度随压缩变化：按卡片自身高度收起次要信息，课名、教室、周次不被裁掉半行。
   被收起的教师仍在悬停卡片、详情与 aria-label 中可见。 */
.schedule-course-card {
  container-type: size;
}

@container (max-height: 85px) {
  .card-teacher {
    display: none;
  }
}

@container (max-height: 71px) {
  .card-title {
    -webkit-line-clamp: 1;
    line-clamp: 1;
  }
}

/* 冲突：报错色内描边 + 课名前的警示图标（颜色之外还有图形线索）。 */
.schedule-course-card.is-conflicted {
  border-color: var(--gf-color-error) !important;
  box-shadow: inset 0 0 0 0.5px var(--gf-color-error);
}
</style>
