<script setup lang="ts">
// 学期→年级→专业选择器。完成初始化后的上下文变更清空课程（防跨学期污染），
// 对齐上游 MajorInfo 交互语义；方案里已有内容时先确认，再清空。
// 研究生模式只有学期一项：研究生数据没有年级与培养方案，课程通过高级检索添加。
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { refDebounced } from '@vueuse/core'
import { AlertCircle, Check, ChevronDown, Compass, Copy, ExternalLink, HelpCircle, Link2, RotateCcw, X } from '@lucide/vue'
import {
  ComboboxAnchor,
  ComboboxContent,
  ComboboxEmpty,
  ComboboxInput,
  ComboboxItem,
  ComboboxItemIndicator,
  ComboboxPortal,
  ComboboxRoot,
  ComboboxTrigger,
  ComboboxViewport,
  DialogContent,
  DialogDescription,
  DialogOverlay,
  DialogPortal,
  DialogRoot,
  DialogTitle,
  PopoverArrow,
  PopoverClose,
  PopoverContent,
  PopoverPortal,
  PopoverRoot,
  PopoverTrigger,
} from 'reka-ui'
import { useI18n } from 'vue-i18n'
import SiteSelect from '@/site/components/SiteSelect.vue'
import { useFlashMessages } from '@/runtime/flash-message'
import { getPkCalendars, getPkGrades, getPkMajors } from '@/runtime/pk-api'
import { useScheduleStore } from '@/site/composables/useScheduleStore'
import type { PkAudience, PkCalendar, PkMajor } from '@/site/types/pk'

const { t } = useI18n()
const { push: flash } = useFlashMessages()
const store = useScheduleStore()
const emit = defineEmits<{ switchAudience: [audience: PkAudience] }>()

// 本科/研究生的方案各存一份，切换不清空任何方案，所以即时生效、无需确认。
const AUDIENCES = [
  { value: 'undergraduate', labelKey: 'schedule.audienceUndergraduate' },
  { value: 'graduate', labelKey: 'schedule.audienceGraduate' },
] as const

const calendars = ref<PkCalendar[]>([])
const grades = ref<number[]>([])
const majors = ref<PkMajor[]>([])
const loading = ref(false)
const showLoading = refDebounced(loading, 150)
const error = ref('')
let isRestoring = false
let selectionRestored = false
// 只接收最后一次选择对应的请求，即使用户切换后又选回了同一项。
let selectionVersion = 0
/** 尚未选到专业的上下文仍属于初始化，即使中途退出或刷新。
 *  初始化期间保留跨设备同步方案；已有完整上下文的变更仍清空课程。 */
let firstSelectionWizard = false

// 选择组件的 modelValue 为 string；选择值本地持有字符串，变更时写回 store。
const calendarValue = ref('')
const gradeValue = ref('')
const majorValue = ref('')

const copied = ref(false)
let copyResetTimer: ReturnType<typeof setTimeout> | undefined

const majorInfoApiUrl = computed(() => {
  const calId = store.state.majorSelected.calendarId ?? (calendars.value.length > 0 ? calendars.value[0].calendarId : 1)
  return `https://1.tongji.edu.cn/api/electionservice/student/getElecStudentInfo?calendarId=${calId}`
})

async function copyQueryUrl() {
  try {
    await navigator.clipboard.writeText(majorInfoApiUrl.value)
    copied.value = true
    flash(t('schedule.copyQueryUrlSuccess'), 'success')
    if (copyResetTimer) clearTimeout(copyResetTimer)
    copyResetTimer = setTimeout(() => {
      copied.value = false
    }, 2000)
  } catch {
    flash(t('common.copyFailed'), 'error')
  }
}

const calendarOptions = computed(() =>
  calendars.value.map((c) => ({ value: String(c.calendarId), label: c.calendarName })),
)
const gradeOptions = computed(() => grades.value.map((g) => ({ value: String(g), label: String(g) })))
const majorOptions = computed(() => majors.value.map((m) => ({ value: m.code, label: m.name })))

function displayMajor(value: string | undefined) {
  return majorOptions.value.find((option) => option.value === value)?.label ?? ''
}

async function loadCalendars(version: number) {
  loading.value = true
  error.value = ''
  try {
    const result = await getPkCalendars(store.state.audience)
    if (version !== selectionVersion) return
    calendars.value = result
    // 回填 store 供课表周次定位/学期日期条消费（会话缓存，不持久化）。
    store.setCalendars(calendars.value)
  } catch (err) {
    if (version !== selectionVersion) return
    error.value = err instanceof Error ? err.message : t('schedule.loadFailed')
  } finally {
    loading.value = false
  }
}

async function loadGrades(calendarId: number, version: number) {
  try {
    const result = await getPkGrades(calendarId)
    if (version === selectionVersion) grades.value = result
  } catch (err) {
    if (version !== selectionVersion) return
    error.value = err instanceof Error ? err.message : t('schedule.loadFailed')
  }
}

async function loadMajors(grade: number, calendarId: number, version: number) {
  try {
    const result = await getPkMajors(grade, calendarId)
    if (version === selectionVersion) majors.value = result
  } catch (err) {
    if (version !== selectionVersion) return
    error.value = err instanceof Error ? err.message : t('schedule.loadFailed')
  }
}

/**
 * 学期/年级/专业任一变更后的课程清理入口。
 * @param skipClear 跳过清空。设备尚未完成专业选择（firstSelectionWizard）
 *  且尚未选到专业（向导未完成）时，选择属于上下文初始化而非变更——清空语义
 *  隐含「课程内容属于本设备上下文」，而方案内容现跨设备同步（#714/#757），
 *  此时清空会把云端同步下来的全部方案清空并以合法 CAS 上传空方案扩散
 *  （issue #795 数据丢失链路）。向导完成后回到「变更即清空」语义。
 */
function resetSelection(skipClear = false) {
  if (!skipClear) store.clearStagedAndSelectedCourses()
  // 换学期/年级/专业清空课程（或首次建立上下文）后立即持久化，避免刷新后
  // 旧课程从 localStorage 复活（与退课同一缺陷族）。
  store.solidify()
}

// 只有初始化时回填保存的选择，不能把恢复操作当成用户切换而清空方案。
async function restoreSelection() {
  const version = ++selectionVersion
  isRestoring = true
  try {
    if (!calendars.value.length || error.value) await loadCalendars(version)
    // 收起时只回填学期字典，不自动切换学期或清空已有方案。
    if (version !== selectionVersion || store.state.isConfigCollapsed || !calendars.value.length || error.value) return
    selectionRestored = true
    const restored = store.state.majorSelected
    firstSelectionWizard = !restored.major
    const graduate = store.isGraduate()
    const calendarId = calendars.value.find(c => c.calendarId === restored.calendarId)?.calendarId
      ?? calendars.value[0].calendarId
    calendarValue.value = String(calendarId)
    const calendarChanged = calendarId !== restored.calendarId
    if (calendarChanged) {
      gradeValue.value = ''
      majorValue.value = ''
      grades.value = []
      majors.value = []
      store.setMajorInfo({ calendarId, grade: undefined, major: undefined })
      // 首次自动选学期保留同步方案，已存学期失效时清理旧课程。
      resetSelection(restored.calendarId === undefined)
    }
    if (graduate) return
    await loadGrades(calendarId, version)
    if (version !== selectionVersion || calendarChanged) return
    if (restored.grade === undefined || !grades.value.includes(restored.grade)) return
    gradeValue.value = String(restored.grade)
    await loadMajors(restored.grade, calendarId, version)
    if (version !== selectionVersion || !restored.major) return
    const major = majors.value.find((item) => item.code === restored.major)
    if (!major) return
    majorValue.value = major.code
    if (!restored.majorName) store.setMajorInfo({ ...restored, majorName: major.name })
  } finally {
    isRestoring = false
  }
}

/** 本次变更是否属于上下文初始化（不清空方案）。本科：向导未选到专业；
 *  研究生没有专业，只看此前是否已选学期。 */
function isInitializing(): boolean {
  if (store.isGraduate()) return !store.state.majorSelected.calendarId
  return firstSelectionWizard && !store.state.majorSelected.major
}

function hasPlanContent(): boolean {
  return store.state.plans.some(
    (plan) => plan.stagedCourses.length > 0 || plan.selectedCourses.length > 0 || plan.customEvents.length > 0,
  )
}

// 清空所有方案是不可撤销的：方案有内容时先确认，确认后再应用这次选择。
const pendingChange = ref<(() => void) | null>(null)
const confirmOpen = computed({
  get: () => pendingChange.value !== null,
  set: (open: boolean) => {
    if (!open) pendingChange.value = null
  },
})

function guardContextChange(apply: () => void) {
  if (isInitializing() || !hasPlanContent()) {
    apply()
    return
  }
  pendingChange.value = apply
}

function confirmContextChange() {
  const apply = pendingChange.value
  pendingChange.value = null
  apply?.()
}

// 一次用户操作只写回一次，避免级联清空重复触发课程重置。
function commitSelection() {
  selectionVersion++
  error.value = ''
  const skipClear = isInitializing()
  store.setMajorInfo({
    calendarId: calendarValue.value ? Number(calendarValue.value) : undefined,
    grade: gradeValue.value ? Number(gradeValue.value) : undefined,
    major: majorValue.value || undefined,
    majorName: displayMajor(majorValue.value) || undefined,
  })
  resetSelection(skipClear)
}

function changeCalendar(value: string) {
  if (value === calendarValue.value) return
  guardContextChange(() => {
    calendarValue.value = value
    gradeValue.value = ''
    majorValue.value = ''
    grades.value = []
    majors.value = []
    commitSelection()
    if (value && !store.isGraduate()) void loadGrades(Number(value), selectionVersion)
  })
}

function changeGrade(value: string) {
  if (value === gradeValue.value) return
  guardContextChange(() => {
    gradeValue.value = value
    majorValue.value = ''
    majors.value = []
    commitSelection()
    if (value && calendarValue.value) void loadMajors(Number(value), Number(calendarValue.value), selectionVersion)
  })
}

function changeMajor(value: string) {
  if (value === majorValue.value) return
  guardContextChange(() => {
    majorValue.value = value
    commitSelection()
  })
}

const hasSelection = computed(() => !!(calendarValue.value || gradeValue.value || majorValue.value))
const isGraduate = computed(() => store.isGraduate())

// ---- 专业代码指南 Popover Hover / Click 交互（高醒目度 + 触感克制） ----
const guideOpen = ref(false)
const guidePinned = ref(false)
let guideHoverTimer: ReturnType<typeof setTimeout> | null = null

// 下拉框收起时也会触发 mouseenter，等鼠标真正移动再弹出指南。
function handleGuideMouseMove() {
  if (guidePinned.value || guideOpen.value || guideHoverTimer) return
  guideHoverTimer = setTimeout(() => {
    guideOpen.value = true
  }, 120)
}

function handleGuideMouseLeave() {
  if (guidePinned.value) return
  if (guideHoverTimer) clearTimeout(guideHoverTimer)
  guideHoverTimer = setTimeout(() => {
    guideOpen.value = false
  }, 240)
}

function cancelGuideHoverTimer() {
  if (guidePinned.value) return
  if (guideHoverTimer) {
    clearTimeout(guideHoverTimer)
    guideHoverTimer = null
  }
}

function handleGuideContentMouseLeave() {
  if (guidePinned.value) return
  if (guideHoverTimer) clearTimeout(guideHoverTimer)
  guideHoverTimer = setTimeout(() => {
    guideOpen.value = false
  }, 200)
}

function handleGuideTriggerClick() {
  if (guidePinned.value) {
    guidePinned.value = false
    guideOpen.value = false
  } else {
    guidePinned.value = true
    guideOpen.value = true
  }
}

watch(guideOpen, (isOpen) => {
  if (!isOpen) {
    guidePinned.value = false
    if (guideHoverTimer) {
      clearTimeout(guideHoverTimer)
      guideHoverTimer = null
    }
  }
})

onMounted(() => {
  // 父页面挂载后才恢复学期编号，收起的摘要和课表预览也需要学期名称及起止日期。
  watch(
    [() => store.state.isConfigCollapsed, () => store.state.majorSelected.calendarId],
    ([collapsed, calendarId]) => {
      if (isRestoring) return
      if (collapsed) {
        if (calendarId === undefined || store.state.calendars.some(c => c.calendarId === calendarId)) return
      } else if (selectionRestored && !error.value) {
        return
      }
      void restoreSelection()
    },
    { immediate: true },
  )
})

onBeforeUnmount(() => {
  selectionVersion++
  if (guideHoverTimer) {
    clearTimeout(guideHoverTimer)
    guideHoverTimer = null
  }
})
</script>

<template>
  <!-- 与方案选择器共用父级网格，DOM 顺序与学期、年级、专业的加载顺序保持一致。 -->
  <div class="contents">
    <div class="min-w-0" :class="isGraduate && '@max-[50rem]/config:col-span-full'">
      <div class="mb-1.5 flex min-h-7 flex-wrap items-center justify-between gap-x-2 gap-y-1">
        <span class="block text-xs font-semibold text-base-content/80">{{ t('schedule.calendar') }}</span>
        <div
          role="group"
          :aria-label="t('schedule.audience')"
          class="inline-flex rounded-lg bg-base-200/80 p-0.5"
          data-testid="schedule-audience-switch"
        >
          <button
            v-for="item in AUDIENCES"
            :key="item.value"
            type="button"
            class="h-6 rounded-md px-2 text-[11px] font-medium motion-safe:transition-colors motion-safe:duration-100 focus-visible:outline-2 focus-visible:outline-offset-1 focus-visible:outline-primary"
            :class="store.state.audience === item.value
              ? 'bg-base-100 text-base-content shadow-xs'
              : 'text-base-content/60 hover:text-base-content'"
            :aria-pressed="store.state.audience === item.value"
            @click="store.state.audience !== item.value && emit('switchAudience', item.value)"
          >
            {{ t(item.labelKey) }}
          </button>
        </div>
      </div>
      <SiteSelect
        :model-value="calendarValue"
        @update:model-value="changeCalendar"
        class="@max-[22rem]/config:px-1.5 @max-[22rem]/config:text-xs"
        :options="calendarOptions"
        :placeholder="t('schedule.selectPlaceholder')"
        :label="t('schedule.calendar')"
      />
    </div>
    <div v-if="!isGraduate" class="min-w-0">
      <div class="mb-1.5 flex min-h-7 items-center">
        <span class="block text-xs font-semibold text-base-content/80">{{ t('schedule.grade') }}</span>
      </div>
      <SiteSelect
        :model-value="gradeValue"
        @update:model-value="changeGrade"
        class="disabled:cursor-not-allowed disabled:bg-base-200/40 disabled:[&_span]:text-base-content/20 @max-[28rem]/config:disabled:px-1.5 @max-[28rem]/config:disabled:text-xs @max-[28rem]/config:disabled:[&>svg]:hidden"
        :options="gradeOptions"
        :disabled="!calendarValue"
        :placeholder="calendarValue ? t('schedule.selectPlaceholder') : t('schedule.selectCalendarFirst')"
        :label="t('schedule.grade')"
      />
    </div>

    <div v-if="!isGraduate" class="min-w-0 @max-[50rem]/config:col-span-full">
      <div class="mb-1.5 flex min-h-7 items-center justify-between gap-1">
        <div class="flex items-center gap-2">
          <span class="text-xs font-semibold text-base-content/80">{{ t('schedule.major') }}</span>
          <PopoverRoot v-model:open="guideOpen">
            <PopoverTrigger
              type="button"
              class="inline-flex items-center gap-1 rounded-md px-1 py-0.5 text-[11px] font-medium text-base-content/55 hover:text-primary focus-visible:outline-2 focus-visible:outline-primary motion-safe:transition-colors motion-safe:duration-100 cursor-help select-none"
              :class="{ 'text-primary': guideOpen }"
              :title="t('schedule.majorCodeHelp')"
              :aria-label="t('schedule.majorCodeHelp')"
              data-testid="schedule-major-code-trigger"
              @mouseenter="cancelGuideHoverTimer"
              @mousemove="handleGuideMouseMove"
              @mouseleave="handleGuideMouseLeave"
              @click="handleGuideTriggerClick"
            >
              <HelpCircle class="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
              <span class="leading-none">{{ t('schedule.majorCodeBadge') }}</span>
            </PopoverTrigger>
            <PopoverPortal>
              <PopoverContent
                side="bottom"
                align="start"
                :side-offset="8"
                :collision-padding="16"
                class="z-[2200] w-[min(380px,calc(100vw-2rem))] rounded-2xl border border-line/80 bg-base-100/98 p-5 shadow-2xl backdrop-blur-xl outline-none text-xs text-base-content data-[state=open]:animate-in data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=open]:fade-in-0 data-[state=closed]:zoom-out-95 data-[state=open]:zoom-in-95 data-[side=bottom]:slide-in-from-top-2 data-[side=top]:slide-in-from-bottom-2 duration-150 ease-out origin-[var(--reka-popper-transform-origin)]"
                @mouseenter="cancelGuideHoverTimer"
                @mouseleave="handleGuideContentMouseLeave"
              >
                <!-- 头部：标题与关闭按钮 -->
                <div class="flex items-start justify-between gap-3 border-b border-line/50 pb-3">
                  <div class="flex items-center gap-2.5">
                    <div class="flex h-8 w-8 shrink-0 items-center justify-center rounded-xl bg-primary/10 text-primary shadow-xs">
                      <Compass class="h-4 w-4" />
                    </div>
                    <div>
                      <h3 class="text-sm font-bold text-base-content leading-none">
                        {{ t('schedule.majorCodeGuideTitle') }}
                      </h3>
                      <p class="mt-1 text-[11px] text-base-content/60">
                        {{ t('schedule.majorCodeGuideSubtitle') }}
                      </p>
                    </div>
                  </div>
                  <PopoverClose
                    type="button"
                    class="rounded-lg p-1 text-base-content/40 hover:text-base-content hover:bg-base-200 transition-colors cursor-pointer"
                    :aria-label="t('schedule.close')"
                  >
                    <X class="h-4 w-4" />
                  </PopoverClose>
                </div>

                <!-- 步骤流 -->
                <div class="mt-3.5 space-y-3">
                  <!-- 步骤 1 -->
                  <div class="flex items-start gap-2.5">
                    <span class="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-base-200 font-mono text-[10px] font-bold text-base-content/70">
                      1
                    </span>
                    <div class="min-w-0 flex-1">
                      <p class="text-[12px] font-medium text-base-content leading-snug">
                        {{ t('schedule.majorCodeStep1Title') }}
                      </p>
                      <div class="mt-1">
                        <a
                          href="https://1.tongji.edu.cn"
                          target="_blank"
                          rel="noopener noreferrer"
                          class="inline-flex items-center gap-1 rounded-md bg-base-200/80 px-2 py-0.5 text-[11px] font-medium text-primary hover:bg-primary/10 hover:underline transition-colors"
                        >
                          <span>{{ t('schedule.openTongji1System') }}</span>
                          <ExternalLink class="h-3 w-3" />
                        </a>
                      </div>
                    </div>
                  </div>

                  <!-- 步骤 2 -->
                  <div class="flex items-start gap-2.5">
                    <span class="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-base-200 font-mono text-[10px] font-bold text-base-content/70">
                      2
                    </span>
                    <div class="min-w-0 flex-1 space-y-1.5">
                      <p class="text-[12px] font-medium text-base-content leading-snug">
                        {{ t('schedule.majorCodeStep2Title') }}
                      </p>
                      <!-- 整合式复制卡片：代码链接预览 + 一体化复制按钮 -->
                      <div class="flex items-center gap-2 rounded-xl border border-line/70 bg-base-200/50 p-1.5 pl-2.5 transition-colors focus-within:border-primary/50">
                        <Link2 class="h-3.5 w-3.5 shrink-0 text-base-content/40" />
                        <span
                          class="min-w-0 flex-1 truncate font-mono text-[11px] text-base-content/75 select-all"
                          :title="majorInfoApiUrl"
                        >
                          {{ majorInfoApiUrl }}
                        </span>
                        <button
                          type="button"
                          class="gf-button gf-button-sm gf-button-secondary shrink-0 gap-1 rounded-lg px-2.5 text-xs transition-transform active:scale-[0.96]"
                          @click="copyQueryUrl"
                        >
                          <Check v-if="copied" class="h-3.5 w-3.5 text-success" />
                          <Copy v-else class="h-3.5 w-3.5 text-base-content/60" />
                          <span :class="copied ? 'text-success font-medium' : ''">
                            {{ copied ? t('schedule.copied') : t('schedule.copy') }}
                          </span>
                        </button>
                      </div>
                    </div>
                  </div>

                  <!-- 步骤 3 -->
                  <div class="flex items-start gap-2.5">
                    <span class="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-base-200 font-mono text-[10px] font-bold text-base-content/70">
                      3
                    </span>
                    <div class="min-w-0 flex-1 space-y-1.5">
                      <p class="text-[12px] font-medium text-base-content leading-snug">
                        {{ t('schedule.majorCodeStep3Title') }}
                      </p>
                      <div class="inline-flex items-center gap-1.5 rounded-lg border border-line/50 bg-base-200/60 px-2 py-1 font-mono text-[11px] text-base-content/80">
                        <span>"profession":</span>
                        <span class="rounded bg-primary/15 px-1.5 py-0.5 font-bold text-primary">"080901"</span>
                      </div>
                      <p class="text-[11px] text-base-content/60 leading-normal">
                        {{ t('schedule.majorCodeStep3Desc') }}
                      </p>
                    </div>
                  </div>

                  <!-- 步骤 4 -->
                  <div class="flex items-start gap-2.5">
                    <span class="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-base-200 font-mono text-[10px] font-bold text-base-content/70">
                      4
                    </span>
                    <div class="min-w-0 flex-1">
                      <p class="text-[12px] font-medium text-base-content leading-snug">
                        {{ t('schedule.majorCodeStep4Title') }}
                      </p>
                    </div>
                  </div>
                </div>

                <!-- 底部提示：轻量警告与提示卡片 -->
                <div class="mt-3.5 flex items-start gap-2 rounded-xl border border-warning/25 bg-warning/5 p-2.5 text-[11px] leading-relaxed text-base-content/70">
                  <AlertCircle class="h-3.5 w-3.5 shrink-0 text-warning mt-0.5" />
                  <div class="space-y-0.5">
                    <p>{{ t('schedule.majorCodeTip') }}</p>
                    <p class="text-base-content/50">{{ t('schedule.majorCodeWarn') }}</p>
                  </div>
                </div>
                <PopoverArrow class="fill-base-100 stroke-line/80" />
              </PopoverContent>
            </PopoverPortal>
          </PopoverRoot>
        </div>
      </div>
      <ComboboxRoot
        :model-value="majorValue"
        :disabled="!gradeValue || majors.length === 0"
        open-on-focus
        open-on-click
        @update:model-value="changeMajor"
      >
        <ComboboxAnchor class="major-input relative block group">
          <ComboboxInput
            class="gf-input gf-input-md w-full pr-9 transition-colors duration-150 disabled:cursor-not-allowed disabled:bg-base-200/40 disabled:text-base-content/40"
            :display-value="displayMajor"
            :placeholder="!gradeValue ? t('schedule.selectGradeFirst') : t('schedule.selectSearchPlaceholder')"
            :aria-label="t('schedule.major')"
            :title="displayMajor(majorValue)"
            data-testid="schedule-major-combobox-input"
          />
          <ComboboxTrigger
            class="absolute inset-y-0 right-0 flex w-9 items-center justify-center text-base-content/45 hover:text-base-content transition-colors cursor-pointer"
            :aria-label="t('schedule.major')"
          >
            <ChevronDown class="h-4 w-4 transition-transform duration-200 group-data-[state=open]:rotate-180" />
          </ComboboxTrigger>
        </ComboboxAnchor>

        <ComboboxPortal>
          <ComboboxContent
            class="gf-menu-surface z-[2100] min-w-[var(--reka-combobox-trigger-width)] max-w-[min(28rem,calc(100vw-2rem))] overflow-hidden rounded-xl border border-line/80 bg-base-100/98 p-1 shadow-2xl backdrop-blur-md outline-none data-[state=open]:animate-in data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=open]:fade-in-0 data-[state=closed]:zoom-out-95 data-[state=open]:zoom-in-95 data-[side=bottom]:slide-in-from-top-1.5 data-[side=top]:slide-in-from-bottom-1.5 duration-150 ease-out origin-[var(--reka-popper-transform-origin)]"
            position="popper"
            :side-offset="6"
            :collision-padding="8"
            align="start"
            :body-lock="false"
            :disable-outside-pointer-events="false"
          >
            <ComboboxEmpty class="px-2.5 py-3 text-center text-sm text-base-content/55" role="status">
              {{ t('schedule.selectSearchEmpty') }}
            </ComboboxEmpty>
            <ComboboxViewport class="gf-scrollbar-thin max-h-[min(18rem,calc(var(--reka-popper-available-height,18rem)-1.5rem))] overflow-y-auto overscroll-contain">
              <ComboboxItem
                v-for="option in majorOptions"
                :key="option.value"
                :value="option.value"
                :text-value="option.label"
                :title="option.label"
                class="flex h-9 w-full cursor-pointer items-center gap-2 rounded-lg px-2.5 text-left text-sm font-medium text-base-content outline-none select-none transition-colors duration-150 hover:bg-base-200/80 data-[highlighted]:bg-primary/10 data-[highlighted]:text-primary"
                :class="option.value === majorValue ? 'bg-primary/10 text-primary font-semibold' : ''"
              >
                <span class="min-w-0 flex-1 truncate">{{ option.label }}</span>
                <ComboboxItemIndicator>
                  <Check class="h-4 w-4 shrink-0 text-primary" />
                </ComboboxItemIndicator>
              </ComboboxItem>
            </ComboboxViewport>
          </ComboboxContent>
        </ComboboxPortal>
      </ComboboxRoot>
    </div>

    <p v-if="error" class="col-span-full @min-[50rem]/config:col-start-3 rounded-lg border border-error/25 bg-error/10 px-3 py-2 text-sm text-error">
      {{ error }}
    </p>
    <!-- 学期下拉为空：区分「无数据」与「加载失败」，引导管理员同步（issue #248）。 -->
    <p
      v-else-if="!loading && calendars.length === 0"
      class="col-span-full @min-[50rem]/config:col-start-3 rounded-lg border border-warning/25 bg-warning/10 px-3 py-2 text-sm text-warning"
    >
      {{ t('schedule.noCalendar') }}
      <span class="mt-1 block text-[12px] text-warning/80">{{ t('schedule.noCalendarHint') }}</span>
    </p>
    <div class="col-span-full @min-[50rem]/config:col-start-3 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs">
      <p class="min-w-0 flex-1 text-pretty text-base-content/60">
        {{ isGraduate ? t('schedule.graduateHint') : t('schedule.majorHint') }}
      </p>
      <button
        type="button"
        class="ml-auto inline-flex items-center gap-1 rounded-lg px-1 py-1.5 text-base-content/60 hover:text-error"
        :class="{ invisible: !hasSelection }"
        :disabled="!hasSelection"
        :title="t('schedule.resetSelectionHint')"
        @click="changeCalendar('')"
      >
        <RotateCcw class="h-3.5 w-3.5" />
        {{ t('schedule.resetSelection') }}
      </button>
    </div>
    <p v-if="loading && showLoading" class="col-span-full @min-[50rem]/config:col-start-3 text-xs text-base-content/60">{{ t('schedule.loading') }}</p>

    <!-- 更换上下文会清空全部方案：有内容时先确认（不可撤销，属于应当阻塞的操作）。 -->
    <DialogRoot v-model:open="confirmOpen">
      <DialogPortal>
        <DialogOverlay class="fixed inset-0 z-[2100] bg-black/40" />
        <DialogContent
          class="fixed left-1/2 top-1/2 z-[2100] w-[88vw] max-w-[380px] -translate-x-1/2 -translate-y-1/2 outline-none"
          data-testid="schedule-context-change-dialog"
        >
          <div class="rounded-2xl border border-line/70 bg-base-100 p-5 shadow-lg">
            <DialogTitle class="text-sm font-bold text-base-content">{{ t('schedule.contextChangeTitle') }}</DialogTitle>
            <DialogDescription class="mt-2 text-[13px] leading-relaxed text-pretty text-base-content/70">
              {{ t('schedule.contextChangeBody') }}
            </DialogDescription>
            <div class="mt-4 flex justify-end gap-2">
              <button type="button" class="gf-button gf-button-md gf-button-ghost" @click="pendingChange = null">
                {{ t('schedule.cancel') }}
              </button>
              <button type="button" class="gf-button gf-button-md gf-button-danger" @click="confirmContextChange">
                {{ t('schedule.contextChangeConfirm') }}
              </button>
            </div>
          </div>
        </DialogContent>
      </DialogPortal>
    </DialogRoot>
  </div>
</template>
