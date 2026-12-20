<script setup lang="ts">
// 排课器主页面（/schedule，course.schedule）—— v2 布局。
// 内容区够宽（容器 ≥66rem）时左右两栏同高：左栏统计卡 + 选课列表内部滚动，右栏课表为主视觉；
// 不够宽时上下堆叠、课表占满整行（按容器宽度而非视口断点，侧边栏展开时也不挤压课表）。
// 点击课程弹出浮动「选择教学班」
// 弹窗（取代内联班级列），避免左右栏高度互相牵制。移动端双 tab（课表/选课）。
// 数据全部走 /api/pk/* JSON API 异步加载（SSR 空壳）；localStorage 持久化由 store 负责。
// 数据过期提示 + 「更新课程」：P11 latest-update 对比本地 updateTime，P12 course-info-sync
// 以全方案课程并集请求，applySyncToAllPlans 各方案保留排课状态。
import { computed, defineAsyncComponent, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import {
  DialogContent, DialogDescription, DialogOverlay, DialogPortal, DialogRoot, DialogTitle,
  DropdownMenuContent, DropdownMenuItem, DropdownMenuPortal, DropdownMenuRoot, DropdownMenuTrigger,
} from 'reka-ui'
import { ArrowRightLeft, Cloud, Download, Loader2, RefreshCw, Star, X } from '@lucide/vue'
import PageHeader from '@/site/components/PageHeader.vue'
import ScheduleExternalToolsTip from '@/site/components/schedule/ScheduleExternalToolsTip.vue'
import ScheduleSyncPanel from '@/site/components/schedule/ScheduleSyncPanel.vue'
import ScheduleConfigSection from '@/site/components/schedule/ScheduleConfigSection.vue'
import ScheduleStatsCard from '@/site/components/schedule/ScheduleStatsCard.vue'
import ScheduleRoughList from '@/site/components/schedule/ScheduleRoughList.vue'
import ScheduleDetailList from '@/site/components/schedule/ScheduleDetailList.vue'
import ScheduleTimeTable from '@/site/components/schedule/ScheduleTimeTable.vue'
import ScheduleModalLoading from '@/site/components/schedule/ScheduleModalLoading.vue'
import { useScheduleStore } from '@/site/composables/useScheduleStore'
import { scheduleSync, startScheduleSync, stopScheduleSync } from '@/site/composables/useScheduleSync'
import { getPkLatestUpdate, syncPkCourseInfo } from '@/runtime/pk-api'
import { useFlashMessages } from '@/runtime/flash-message'
import { codesToCsvRows, codesToXlsRows, downloadCsv, downloadXls, jsonToCsv, xlsRowsToXml } from '@/site/utils/pkExport'
import { fetchPage } from '@/runtime/router'
import { createSectionTimesRefresher } from '@/site/utils/sectionTimesRefresh'
import { handoffTokenFromHash } from '@/site/utils/scheduleHandoff'
import type { LayoutPayload, SchedulePageProps } from '@gooseforum/client'
import type { PkConflictItem } from '@/site/utils/pkConflict'
import type { PkAudience, PkCourseDetail, PkCourseOnTable, PkStagedCourse } from '@/site/types/pk'

const ScheduleCoursePicker = defineAsyncComponent({
  loader: () => import('@/site/components/schedule/ScheduleCoursePicker.vue'),
  loadingComponent: ScheduleModalLoading,
  delay: 150,
})
const ScheduleCellPicker = defineAsyncComponent({
  loader: () => import('@/site/components/schedule/ScheduleCellPicker.vue'),
  loadingComponent: ScheduleModalLoading,
  delay: 150,
})
const ScheduleCustomEventDialog = defineAsyncComponent({
  loader: () => import('@/site/components/schedule/ScheduleCustomEventDialog.vue'),
  loadingComponent: ScheduleModalLoading,
  delay: 150,
})
const ScheduleHandoffDialog = defineAsyncComponent({
  loader: () => import('@/site/components/schedule/ScheduleHandoffDialog.vue'),
  loadingComponent: ScheduleModalLoading,
  delay: 150,
})
const ScheduleDetailCard = defineAsyncComponent({
  loader: () => import('@/site/components/schedule/ScheduleDetailCard.vue'),
  loadingComponent: ScheduleModalLoading,
  delay: 150,
})

const pageProps = defineProps<{
  layout: LayoutPayload
  props: SchedulePageProps
}>()

const { t } = useI18n()
const store = useScheduleStore()

const isMobile = ref(false)
const mobileTab = ref<'timetable' | 'list'>('timetable')

const MOBILE_TABS = [
  { key: 'timetable', labelKey: 'schedule.timetable' },
  { key: 'list', labelKey: 'schedule.pickCourses' },
] as const

/** 移动端 tab 方向键切换（WAI-ARIA APG Tabs，issue #227）。 */
function handleMobileTabKeydown(event: KeyboardEvent) {
  const current = MOBILE_TABS.findIndex((tab) => tab.key === mobileTab.value)
  let next: number | undefined
  if (event.key === 'ArrowRight') next = (current + 1) % MOBILE_TABS.length
  else if (event.key === 'ArrowLeft') next = (current - 1 + MOBILE_TABS.length) % MOBILE_TABS.length
  else if (event.key === 'Home') next = 0
  else if (event.key === 'End') next = MOBILE_TABS.length - 1
  if (next === undefined) return
  event.preventDefault()
  mobileTab.value = MOBILE_TABS[next].key
  const buttons = (event.currentTarget as HTMLElement).parentElement?.querySelectorAll<HTMLButtonElement>('[role="tab"]')
  buttons?.[next]?.focus()
}

const pickerOpen = ref(false)
const pickerTab = ref<'search' | undefined>()

function openPicker(tab?: 'search') {
  pickerTab.value = tab
  pickerOpen.value = true
}
const customizeOpen = ref(false)
/** 研究生模式点空格打开占位弹窗时预填的星期/节次。 */
const customizePreset = ref<{ day: number; section: number } | null>(null)

function openCustomize() {
  customizePreset.value = null
  customizeOpen.value = true
}
/** 点击课程 → 浮动「选择教学班」弹窗（内容 = ScheduleDetailList）。 */
const classPickOpen = ref(false)

function openClassPicker(course: PkStagedCourse) {
  store.setClickedCourseInfo({
    courseCode: course.courseCode,
    courseName: course.courseNameReserved || course.courseName,
  })
  classPickOpen.value = true
}

/** 「时间待定」条中的课程：按课号找到备选课程后打开选班弹窗。 */
function openClassPickerByCode(courseCode: string) {
  const course = store.state.commonLists.stagedCourses.find((item) => item.courseCode === courseCode)
  if (course) openClassPicker(course)
}

function classPickerSummary(course: PkStagedCourse): string {
  const nature = course.courseNature?.[0]?.trim() || (
    course.courseType === '必' ? t('schedule.classPickerRequired')
      : course.courseType === '选' ? t('schedule.classPickerElective') : course.courseType
  )
  return [
    t('schedule.credit', { credit: course.credit }),
    nature,
    t('schedule.classPickerCount', course.courseDetail.length),
  ].filter(Boolean).join(' · ')
}

/**
 * 「交给 Agent」票据弹窗。首次打开后保持挂载，关掉再开时粘贴内容还在
 * （例如先去切换学期再回来导入）。#import= 令牌只在 fragment 里，读完即从地址栏移除。
 */
const handoffOpen = ref(false)
const handoffMounted = ref(false)
const handoffToken = ref<string | undefined>()

function openHandoff(token?: string) {
  handoffToken.value = token
  handoffMounted.value = true
  handoffOpen.value = true
}

function consumeImportHash() {
  const token = handoffTokenFromHash(window.location.hash)
  if (!token) return
  history.replaceState(history.state, '', window.location.pathname + window.location.search)
  openHandoff(token)
}

/** 选择教学班弹窗内的快捷课评面板展开状态。 */
const detailReviewOpen = ref(false)

watch(classPickOpen, (open) => {
  if (!open) {
    detailReviewOpen.value = false
  }
})

const detailCourse = ref<PkCourseOnTable | null>(null)
/** 点击课表空白格 → 该时段备选课程选择框（day/section 为点击位置）。 */
const cellPick = ref<{ day: number; section: number } | null>(null)
/** 同时段替换目标课程（从 ScheduleDetailCard 点击「同时段替换」发起） */
const replacingCourse = ref<PkCourseOnTable | null>(null)

const updatingCourses = ref(false)
const syncingPlans = ref(false)

const { push: flash } = useFlashMessages()

/** 方案从列表移入独立恢复草稿后显示非阻塞提示。 */
watch(scheduleSync.notice, (message) => {
  if (!message) return
  flash(t('planSync.archived'), 'info')
  scheduleSync.clearNotice()
})

watch(scheduleSync.mergeBlocked, (blocked) => {
  if (blocked)
    flash(
      t(
        scheduleSync.mergeBlockedReason.value === 'rejected'
          ? 'planSync.rejected'
          : 'planSync.capacity',
      ),
      'error',
    )
})

async function syncPlans() {
  if (syncingPlans.value) return
  if (!pageProps.layout.viewer?.isAuthenticated) {
    flash(t('schedule.syncLoginRequired'), 'warning')
    return
  }
  if (scheduleSync.needsOwnerConfirmation()) {
    // 归属确认就在同步面板的卡片里：带用户过去并聚焦按钮，而不是再弹一个原生确认框。
    const adopt = document.getElementById('schedule-adopt-plans')
    const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches
    adopt?.scrollIntoView({ block: 'center', behavior: reduceMotion ? 'auto' : 'smooth' })
    adopt?.focus({ preventScroll: true })
    return
  }
  syncingPlans.value = true
  try {
    const ok = await scheduleSync.saveNow()
    if (scheduleSync.mergeBlocked.value || scheduleSync.conflicts.value.length) return
    flash(ok ? t('schedule.syncSaved') : t('schedule.syncFailed'), ok ? 'success' : 'error')
  } finally {
    syncingPlans.value = false
  }
}

/** 学期字典由 MajorSelector 的 loadCalendars 回填 store（P1 含起止日期），
 * 此处不重复请求。 */
// ---- 数据过期检查与同步 ----
async function checkDataOutdated() {
  store.loadSolidifyTime()
  try {
    const latest = await getPkLatestUpdate()
    const latestSyncAt = latest.latestSyncAt ?? ''
    store.setLatestUpdateTime(latestSyncAt)
    if (store.state.updateTime === '') {
      // 首次进入且已有已选课程：不清空用户数据，仅记录同步时间（防数据丢失）。
      const hasSelection = store.state.plans.some((plan) => plan.selectedCourses.length > 0)
      if (!hasSelection) {
        store.syncLatestData()
      } else {
        store.setUpdateTime(latestSyncAt)
      }
      return
    }
    store.setDataOutdated(store.state.updateTime !== latestSyncAt)
  } catch {
    // P11 不可用（#187 未合入）：静默，不提示过期。
    store.setDataOutdated(false)
  }
}

/** 全方案课程并集（同步请求用）。 */
function allPlansCourseCodes(): { majorCodes: string[]; otherCodes: string[] } {
  const major = new Set<string>()
  const other = new Set<string>()
  for (const plan of store.state.plans) {
    for (const course of plan.stagedCourses) {
      const isExclusive = course.courseDetail.some((detail) => detail.isExclusive === true)
      if (isExclusive) major.add(course.courseCode)
      else other.add(course.courseCode)
    }
  }
  return { majorCodes: [...major], otherCodes: [...other] }
}

async function updateCourses() {
  if (updatingCourses.value) return
  const { calendarId, grade, major } = store.state.majorSelected
  const { majorCodes, otherCodes } = allPlansCourseCodes()
  const codes = [...new Set([...majorCodes, ...otherCodes])]
  if (!codes.length) {
    flash(t('schedule.noCoursesToUpdate'))
    return
  }
  if (calendarId === undefined) {
    flash(t('schedule.updateNeedsTerm'), 'warning')
    return
  }

  updatingCourses.value = true
  try {
    const result = await syncPkCourseInfo({
      calendarId,
      majorCourseCodes: majorCodes,
      otherCourseCodes: otherCodes,
      majorInfo: { grade: grade ?? 0, code: major ?? '' },
    })
    if (store.state.majorSelected.calendarId !== calendarId) return
    const count = codes.filter(code => result[code]?.length).length
    if (count) store.applySyncToAllPlans(result)
    if (count === codes.length) {
      flash(t('schedule.coursesUpdated'), 'success')
    } else {
      flash(t('schedule.coursesMissing', { count, missing: codes.length - count }), 'warning')
    }
  } catch (err) {
    flash(err instanceof Error ? err.message : t('api.pkCourseInfoSyncFailed'), 'error')
  } finally {
    updatingCourses.value = false
  }
}

// ---- 冲突处理（容忍式：仅 flash 提示，不弹窗）----
function handleConflict(_detail: PkCourseDetail, conflicts: PkConflictItem[]) {
  const first = conflicts[0]?.courseName ?? ''
  flash(
    conflicts.length > 1
      ? t('schedule.stagedWithConflicts', { course: first, count: conflicts.length })
      : t('schedule.stagedWithConflict', { course: first }),
    'warning',
  )
}

// ---- 课表点击 ----
function handleOpenDetail(course: PkCourseOnTable) {
  detailCourse.value = course
}

function handleCellClick(day: number, section: number) {
  // 研究生课程没有上课时间，按时段查课没有意义：空格直接用于添加占位。
  if (store.isGraduate()) {
    customizePreset.value = { day, section }
    customizeOpen.value = true
    return
  }
  // 点击课表空格：弹出该时段可选课程
  replacingCourse.value = null
  cellPick.value = { day, section }
}

function handleReplaceCourse(course: PkCourseOnTable) {
  replacingCourse.value = course
  detailCourse.value = null
  cellPick.value = {
    day: course.occupyDay,
    section: course.occupyTime[0] ?? 1,
  }
}

function handleCloseCellPicker() {
  cellPick.value = null
  replacingCourse.value = null
}

function handleReplacedCourse(from: string, to: string) {
  flash(t('schedule.replaceSuccess', { from, to }), 'success')
  cellPick.value = null
  replacingCourse.value = null
}

// ---- 导出（CSV/XLS 菜单保留在页头；PNG 在课表工具条内）----
// Reka handles viewport collisions, keyboard navigation and focus restoration.
function exportableClassCodes(): string[] {
  const codes: string[] = []
  for (const plan of store.state.plans) {
    if (plan.id !== store.state.activePlanId) continue
    for (const course of plan.stagedCourses) {
      for (const detail of course.courseDetail) {
        if (detail.status === 1 || detail.status === 2) codes.push(detail.code)
      }
    }
  }
  return codes
}

function exportCsv() {
  const codes = exportableClassCodes()
  if (codes.length === 0) {
    flash(t('schedule.exportEmpty'), 'warning')
    return
  }
  const rows = codesToCsvRows(codes, store.state.commonLists.stagedCourses)
  downloadCsv('yourtj-schedule.csv', jsonToCsv(rows))
}

function exportXls() {
  const codes = exportableClassCodes()
  if (codes.length === 0) {
    flash(t('schedule.exportEmpty'), 'warning')
    return
  }
  const rows = codesToXlsRows(codes, store.state.commonLists.stagedCourses)
  downloadXls('yourtj-schedule.xls', xlsRowsToXml(rows))
}

/** 作息表静默刷新器：管理端保存新节次作息后，回到本页（bfcache/切前台）自动同步。 */
const sectionTimesRefresher = createSectionTimesRefresher(
  {
    fetchPayload: () => fetchPage(new URL(window.location.href)),
    apply: (times) => store.setSectionTimeOverrides(times),
  },
  { initial: pageProps.props.sectionTimes ?? [] },
)

/** bfcache 恢复（pageshow.persisted）→ 静默刷新作息表。 */
function handlePageShow(event: PageTransitionEvent) {
  if (event.persisted) void sectionTimesRefresher.refresh()
}

/** 切回前台（visibilitychange visible）→ 静默刷新作息表。 */
function handleVisibilityChange() {
  if (document.visibilityState === 'visible') void sectionTimesRefresher.refresh()
}

/** 云同步只覆盖本科方案：研究生模式或未登录时不启动。 */
function startSyncForViewer() {
  const viewer = pageProps.layout.viewer
  if (store.isGraduate() || !viewer?.isAuthenticated) return
  startScheduleSync(viewer.id)
  // 本地加载后逐方案对账；不相交修改自动合并，重叠字段留待用户选择。
  void scheduleSync.syncOnPageEnter()
}

/**
 * 切换本科生/研究生。顺序不能反：同步器按 store.state.plans 与云端对账，
 * 若换入研究生方案时同步仍在运行，本科云端方案会被当作「本地已删除」。
 * 因此先停同步，再换命名空间；回到本科后从本科命名空间加载完毕再启动同步。
 */
function switchAudience(next: PkAudience) {
  stopScheduleSync()
  store.setAudience(next)
  startSyncForViewer()
}

onMounted(() => {
  store.loadSolidify()
  // 后台作息覆盖（SSR props 注入；未配置为 undefined → 空数组走默认表）。
  store.setSectionTimeOverrides(pageProps.props.sectionTimes ?? [])
  const query = window.matchMedia('(max-width: 767px)')
  const apply = () => {
    isMobile.value = query.matches
  }
  apply()
  query.addEventListener('change', apply)
  window.addEventListener('pageshow', handlePageShow)
  window.addEventListener('hashchange', consumeImportHash)
  document.addEventListener('visibilitychange', handleVisibilityChange)
  void checkDataOutdated()
  // 云同步（#537）：SSR layout.viewer 判定登录态；未登录不 start（零网络请求）。
  // viewer 可为 undefined（e2e fixture / 轻量宿主传空 layout），视为未登录。
  startSyncForViewer()
  consumeImportHash()
})

watch(() => [pageProps.layout.viewer?.id, pageProps.layout.viewer?.isAuthenticated] as const, () => {
  stopScheduleSync()
  startSyncForViewer()
})

onBeforeUnmount(() => {
  window.removeEventListener('pageshow', handlePageShow)
  window.removeEventListener('hashchange', consumeImportHash)
  document.removeEventListener('visibilitychange', handleVisibilityChange)
  sectionTimesRefresher.dispose()
  scheduleSync.flushPendingUpload()
  stopScheduleSync()
})
</script>

<template>
  <div class="pb-12 lg:pb-1">
    <PageHeader :title="t('schedule.title')" :description="t('schedule.subtitle')">
      <template #badge>
        <ScheduleExternalToolsTip />
      </template>
      <template #actions>
        <div class="flex flex-wrap items-center gap-2">
          <button
            type="button"
            class="gf-button gf-button-md gf-button-outline"
            :disabled="updatingCourses"
            @click="updateCourses"
          >
            <Loader2 v-if="updatingCourses" class="h-4 w-4 animate-spin" />
            <RefreshCw v-else class="h-4 w-4" />
            {{ updatingCourses ? t('schedule.updatingCourses') : t('schedule.updateCourses') }}
          </button>
          <!-- 页面只有一个主操作（选课列表的「选择课程」），同步与导出都是次要操作。 -->
          <button
            v-if="!store.isGraduate()"
            type="button"
            class="gf-button gf-button-md gf-button-outline"
            data-testid="schedule-handoff-open"
            @click="openHandoff()"
          >
            <ArrowRightLeft class="h-4 w-4" />
            {{ t('schedule.handoff.entry') }}
          </button>
          <button
            v-if="!store.isGraduate()"
            type="button"
            class="gf-button gf-button-md gf-button-outline"
            data-testid="schedule-cloud-sync"
            :disabled="syncingPlans"
            @click="syncPlans"
          >
            <Loader2 v-if="syncingPlans" class="h-4 w-4 animate-spin" />
            <Cloud v-else class="h-4 w-4" />
            {{ syncingPlans ? t('schedule.syncSyncing') : t('schedule.cloudSync') }}
          </button>
          <DropdownMenuRoot :modal="false">
            <DropdownMenuTrigger as-child>
              <button type="button" class="gf-button gf-button-md gf-button-outline">
                <Download class="h-4 w-4" />
                {{ t('schedule.export') }}
              </button>
            </DropdownMenuTrigger>
            <DropdownMenuPortal>
              <DropdownMenuContent
                side="bottom"
                align="end"
                :side-offset="6"
                :collision-padding="16"
                class="gf-menu-surface z-30 w-48 max-w-[calc(100vw-2rem)] p-1"
              >
                <DropdownMenuItem as-child @select="exportCsv">
                  <button type="button" class="gf-menu-item w-full">
                    {{ t('schedule.exportCsv') }}
                  </button>
                </DropdownMenuItem>
                <DropdownMenuItem as-child @select="exportXls">
                  <button type="button" class="gf-menu-item w-full">
                    {{ t('schedule.exportXls') }}
                  </button>
                </DropdownMenuItem>
              </DropdownMenuContent>
            </DropdownMenuPortal>
          </DropdownMenuRoot>
        </div>
      </template>
    </PageHeader>

    <ScheduleSyncPanel class="mt-4 mx-3 sm:mx-0" />
    <ScheduleConfigSection class="mt-4 mx-3 sm:mx-0" @switch-audience="switchAudience" />

    <!-- 移动端：双 tab（课表/选课），教学班选择走弹窗 -->
    <div v-if="isMobile" class="mt-3 space-y-3 px-3 sm:px-0">
      <ScheduleStatsCard />

      <div role="tablist" aria-label="schedule tabs" class="flex gap-1 rounded-lg border border-line/60 bg-base-200/40 p-1">
        <button
          v-for="tab in MOBILE_TABS"
          :id="`schedule-tab-${tab.key}`"
          :key="tab.key"
          type="button"
          role="tab"
          :aria-selected="mobileTab === tab.key"
          :aria-controls="`schedule-panel-${tab.key}`"
          :tabindex="mobileTab === tab.key ? 0 : -1"
          class="gf-tab flex-1"
          :class="mobileTab === tab.key ? 'gf-tab-active' : 'gf-tab-idle'"
          @click="mobileTab = tab.key"
          @keydown="handleMobileTabKeydown"
        >
          {{ t(tab.labelKey) }}
        </button>
      </div>

      <ScheduleTimeTable
        v-if="mobileTab === 'timetable'"
        id="schedule-panel-timetable"
        role="tabpanel"
        aria-labelledby="schedule-tab-timetable"
        tabindex="-1"
        @open-detail="handleOpenDetail"
        @cell-click="handleCellClick"
        @customize="openCustomize"
        @open-course="openClassPickerByCode"
      />
      <ScheduleRoughList
        v-if="mobileTab === 'list'"
        id="schedule-panel-list"
        role="tabpanel"
        aria-labelledby="schedule-tab-list"
        tabindex="-1"
        @open-picker="openPicker"
        @open-detail="openClassPicker"
      />
    </div>

    <!-- 桌面/平板：容器够宽时左右并排，否则上下堆叠（课表始终占满可用宽度）。 -->
    <div v-else class="@container/schedule mt-4">
      <div class="grid min-w-0 grid-cols-1 gap-4 @min-[66rem]/schedule:grid-cols-[22rem_minmax(0,1fr)] @min-[66rem]/schedule:grid-rows-[minmax(57.5rem,auto)]">
        <div class="flex min-h-0 min-w-0 flex-col gap-3">
          <ScheduleStatsCard />
          <ScheduleRoughList class="@min-[66rem]/schedule:flex-1" @open-picker="openPicker" @open-detail="openClassPicker" />
        </div>
        <!-- 并排时课表黏在站点头下方并限高，左栏再长也始终能看到整张课表。 -->
        <ScheduleTimeTable
          class="@min-[66rem]/schedule:sticky @min-[66rem]/schedule:top-(--schedule-sticky-top) @min-[66rem]/schedule:max-h-[calc(100dvh-var(--schedule-sticky-top)-12px)] @min-[66rem]/schedule:self-start"
          @open-detail="handleOpenDetail"
          @cell-click="handleCellClick"
          @customize="openCustomize"
          @open-course="openClassPickerByCode"
        />
      </div>
    </div>


    <ScheduleCoursePicker v-if="pickerOpen" :open="pickerOpen" :initial-tab="pickerTab" @close="pickerOpen = false" />
    <ScheduleCellPicker
      v-if="cellPick !== null"
      :open="cellPick !== null"
      :day="cellPick?.day ?? null"
      :section="cellPick?.section ?? null"
      :replacing-course="replacingCourse"
      @close="handleCloseCellPicker"
      @conflict="handleConflict"
      @staged="flash(t('schedule.stagedSuccess'), 'success')"
      @replaced="handleReplacedCourse"
    />
    <ScheduleCustomEventDialog v-if="customizeOpen" :open="customizeOpen" :preset="customizePreset" @close="customizeOpen = false" />
    <ScheduleHandoffDialog
      v-if="handoffMounted"
      :open="handoffOpen"
      :signed-in="Boolean(layout.viewer?.isAuthenticated)"
      :initial-token="handoffToken"
      @close="handoffOpen = false"
      @switch-audience="switchAudience('undergraduate')"
    />
    <ScheduleDetailCard v-if="detailCourse !== null" :course="detailCourse" @close="detailCourse = null" @replace="handleReplaceCourse" />

    <!-- 选择教学班弹窗：点击已选课程弹出（浮动，取代内联班级列） -->
    <DialogRoot :open="classPickOpen" @update:open="classPickOpen = $event">
      <DialogPortal>
        <DialogOverlay class="fixed inset-0 z-[2100] bg-black/40 backdrop-blur-[2px]" />
        <DialogContent
          class="fixed left-1/2 top-1/2 z-[2100] flex h-[85vh] max-h-[85vh] w-[92vw] -translate-x-1/2 -translate-y-1/2 flex-col overflow-hidden rounded-2xl border border-line/70 bg-base-100 shadow-2xl outline-none transition-[max-width] duration-300 ease-out"
          :class="detailReviewOpen ? 'max-w-[1040px]' : 'max-w-[640px]'"
        >
          <ScheduleDetailList
            v-model:review-panel-open="detailReviewOpen"
            @conflict="handleConflict"
            @staged="flash(t('schedule.stagedSuccess'), 'success')"
          >
            <template #header="{ course, rating }">
              <header class="grid shrink-0 grid-cols-[minmax(0,1fr)_auto] items-center gap-x-2 gap-y-1 border-b border-line/60 px-4 py-3 sm:px-5 sm:py-3.5">
                <div class="flex min-w-0 flex-wrap items-center gap-x-2 gap-y-1">
                  <DialogTitle class="break-words text-base font-bold text-base-content">
                    {{ store.state.clickedCourseInfo.courseName || t('schedule.classPickerTitle') }}
                  </DialogTitle>
                  <span v-if="course" class="rounded bg-base-200 px-1.5 py-0.5 text-xs font-semibold tabular-nums text-base-content/70">
                    {{ course.courseCode }}
                  </span>
                </div>
                <div class="flex items-center gap-2 shrink-0">
                  <button
                    type="button"
                    class="gf-button gf-button-sm gap-1.5 rounded-xl border border-line/70 bg-base-100 px-3 text-xs font-semibold text-base-content/80 shadow-xs transition-all hover:bg-base-200 hover:text-base-content active:scale-[0.96] focus-visible:outline-2 focus-visible:outline-primary"
                    :class="{ 'border-primary/50 bg-primary/10 text-primary hover:bg-primary/15': detailReviewOpen }"
                    :aria-expanded="detailReviewOpen"
                    @click="detailReviewOpen = !detailReviewOpen"
                  >
                    <Star class="h-3.5 w-3.5" :class="detailReviewOpen ? 'fill-warning text-warning' : 'text-base-content/50'" />
                    <span v-if="rating != null" class="font-bold tabular-nums text-amber-500">{{ rating.toFixed(1) }}</span>
                    <span>{{ detailReviewOpen ? t('schedule.hideReviews') : t('schedule.reviews') }}</span>
                  </button>

                  <button
                    type="button"
                    class="gf-icon-button rounded-xl"
                    :aria-label="t('common.close')"
                    @click="classPickOpen = false"
                  >
                    <X class="h-4 w-4" />
                  </button>
                </div>
                <DialogDescription v-if="course" class="col-span-full text-xs font-medium text-base-content/75">
                  {{ classPickerSummary(course) }}
                </DialogDescription>
              </header>
            </template>
          </ScheduleDetailList>
        </DialogContent>
      </DialogPortal>
    </DialogRoot>
  </div>
</template>
