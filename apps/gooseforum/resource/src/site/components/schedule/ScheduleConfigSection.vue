<script setup lang="ts">
// 顶部配置栏沿用 store 的折叠记忆，收起时显示当前方案与专业摘要。
// 学期字段旁的分段按钮切换本科生/研究生（见 ScheduleMajorSelector），事件经此转给页面，
// 由页面负责云同步的停启。
import { computed, onMounted } from 'vue'
import SectionHeader from '@/site/components/SectionHeader.vue'
import { useI18n } from 'vue-i18n'
import { Check, ChevronDown, ChevronUp } from '@lucide/vue'
import SchedulePlanBadge from './SchedulePlanBadge.vue'
import type { PkAudience } from '@/site/types/pk'
import SchedulePlanBar from '@/site/components/schedule/SchedulePlanBar.vue'
import ScheduleMajorSelector from '@/site/components/schedule/ScheduleMajorSelector.vue'
import { CONFIG_COLLAPSED_STORAGE_KEY, useScheduleStore } from '@/site/composables/useScheduleStore'

const { t } = useI18n()
const store = useScheduleStore()
const emit = defineEmits<{ switchAudience: [audience: PkAudience] }>()

const isGraduate = computed(() => store.state.audience === 'graduate')

const COLLAPSED_STORAGE_KEY = CONFIG_COLLAPSED_STORAGE_KEY

const isCollapsed = computed({
  get: () => store.state.isConfigCollapsed,
  set: (val: boolean) => store.setConfigCollapsed(val),
})

onMounted(() => {
  try {
    const saved = localStorage.getItem(COLLAPSED_STORAGE_KEY)
    if (saved === '1') {
      store.setConfigCollapsed(true)
    } else if (saved === '0') {
      store.setConfigCollapsed(false)
    }
  } catch {
    // ignore
  }
})

function collapse() {
  store.setConfigCollapsed(true)
}

function expand() {
  store.setConfigCollapsed(false)
}

function toggle() {
  store.setConfigCollapsed(!store.state.isConfigCollapsed)
}

defineExpose({
  isCollapsed,
  collapse,
  expand,
  toggle,
})

const isConfigComplete = computed(() => store.isMajorSelected())

const activePlanName = computed(() => {
  const plan = store.state.plans.find((p) => p.id === store.state.activePlanId)
  return plan?.name ?? t('schedule.planDefaultName', { n: 1 })
})

const activeCalendarName = computed(() => {
  const calId = store.state.majorSelected.calendarId
  if (!calId) return ''
  const cal = store.state.calendars.find((c) => c.calendarId === calId)
  return cal?.calendarName ?? ''
})

const summaryParts = computed(() => {
  if (isGraduate.value) return [activeCalendarName.value, t('schedule.audienceGraduate')].filter(Boolean)
  const { majorName, major } = store.state.majorSelected
  return [activeCalendarName.value, majorName || major || t('schedule.unselectedMajor')].filter(Boolean)
})

const summaryTooltip = computed(() => [activePlanName.value, ...summaryParts.value].join(' · '))
</script>

<template>
  <div class="schedule-config-section gf-panel @container/config rounded-2xl border border-line/70">
    <SectionHeader :title="isGraduate ? t('schedule.configTitleGraduate') : t('schedule.configTitle')" class="min-h-12 flex-wrap gap-y-1 py-1.5! @max-[22rem]/config:px-2! @max-[22rem]/config:gap-x-1! [&_h2]:text-base [&>div:last-child]:ml-auto [&>div:last-child]:max-w-full">
      <template #actions>
        <div class="flex flex-wrap items-center justify-end gap-x-2 gap-y-1 @max-[20.5rem]/config:gap-x-1">
          <span
            v-if="isConfigComplete && !isGraduate"
            role="status"
            aria-live="polite"
            data-testid="schedule-config-ready-card"
            class="inline-flex items-center gap-1 text-xs text-success"
          >
            <Check class="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
            {{ t('schedule.majorConfigReady') }}
          </span>
          <button
            type="button"
            class="gf-button gf-button-sm gap-1"
            :title="isCollapsed ? t('schedule.expandSettingsHint') : t('schedule.collapseSettingsHint')"
            :aria-expanded="!isCollapsed"
            :class="[
              isCollapsed && !isConfigComplete ? 'gf-button-primary' : 'gf-button-ghost',
              isConfigComplete && '@max-[20.5rem]/config:px-1! @max-[20.5rem]/config:[&>svg]:hidden',
            ]"
            @click="toggle"
          >
            {{ isCollapsed ? t('schedule.expandSettings') : t('schedule.collapseSettings') }}
            <ChevronDown v-if="isCollapsed" class="h-3.5 w-3.5" />
            <ChevronUp v-else class="h-3.5 w-3.5" />
          </button>
        </div>
      </template>
    </SectionHeader>

    <div
      v-if="isCollapsed"
      role="button"
      tabindex="0"
      :title="summaryTooltip"
      :aria-label="summaryTooltip + ' · ' + t('schedule.expandSettingsHint')"
      class="flex min-w-0 cursor-pointer items-center gap-2 rounded-b-2xl px-4 py-3 text-xs hover:bg-base-200/40 focus-visible:outline-2 focus-visible:outline-primary"
      data-testid="schedule-config-collapsed-bar"
      @click="expand"
      @keydown.enter.prevent="expand"
      @keydown.space.prevent="expand"
    >
      <SchedulePlanBadge :name="activePlanName" class="max-w-[45%]" />
      <span class="min-w-0 truncate font-medium">
        <template v-for="(part, index) in summaryParts" :key="index">
          <span v-if="index" class="mx-2" aria-hidden="true">·</span>
          <span>{{ part }}</span>
        </template>
      </span>
    </div>

    <div
      v-show="!isCollapsed"
      class="grid grid-cols-[minmax(0,1.8fr)_minmax(0,1fr)] items-end gap-x-3 gap-y-2 p-3"
      :class="isGraduate
        ? '@min-[50rem]/config:grid-cols-[min(25%,21rem)_auto_minmax(12rem,1fr)_minmax(0,2.05fr)]'
        : '@min-[50rem]/config:grid-cols-[min(25%,21rem)_auto_minmax(12rem,1fr)_minmax(7rem,0.55fr)_minmax(0,1.5fr)]'"
      data-testid="schedule-config-expanded-wrap"
    >
      <SchedulePlanBar />
      <div aria-hidden="true" class="hidden row-span-2 mx-1 w-px self-stretch bg-line @min-[50rem]/config:block" />
      <ScheduleMajorSelector :key="store.state.remoteRevision ?? 0" @switch-audience="emit('switchAudience', $event)" />
    </div>
  </div>
</template>
