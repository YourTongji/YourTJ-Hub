<script setup lang="ts">
// 当前方案的入表课程数、在修学分及分类、总学时与冲突门数。
// 数据来自 store.stats()（deriveConflicts 同判据，仅统计真实课程冲突）。
import { computed } from 'vue'
import SectionHeader from '@/site/components/SectionHeader.vue'
import { useI18n } from 'vue-i18n'
import { AlertTriangle, ChevronDown } from '@lucide/vue'
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from 'reka-ui'
import { useScheduleStore } from '@/site/composables/useScheduleStore'

const { t } = useI18n()
const store = useScheduleStore()

const stats = computed(() => store.stats())
</script>

<template>
  <div class="gf-panel grid grid-cols-4 gap-1.5 rounded-2xl border border-line/70 p-2 pt-0 sm:gap-2 sm:p-2.5 sm:pt-0">
    <SectionHeader :title="t('schedule.statsTitle')" class="col-span-full -mx-2 min-h-12 sm:-mx-2.5 py-1.5! [&_h2]:text-base">
      <template #actions>
        <PopoverRoot>
          <PopoverTrigger as-child>
            <button
              type="button"
              class="group flex h-8 max-w-[45vw] cursor-pointer items-center gap-1 rounded-lg px-2 text-sm font-semibold text-primary hover:bg-primary/10 focus-visible:outline-2 focus-visible:outline-primary data-[state=open]:bg-primary/10"
            >
              <span class="truncate">{{ t('academicCredits.breakdown') }}</span>
              <ChevronDown aria-hidden="true" class="h-3.5 w-3.5 shrink-0 group-data-[state=open]:rotate-180" />
            </button>
          </PopoverTrigger>
          <PopoverPortal>
            <PopoverContent
              side="bottom"
              align="end"
              :side-offset="8"
              :collision-padding="12"
              :aria-label="t('academicCredits.breakdown')"
              class="z-[2200] max-h-[var(--reka-popover-content-available-height)] w-[min(320px,calc(100vw-1.5rem))] overflow-y-auto rounded-2xl border border-line/80 bg-base-100 p-4 text-sm text-base-content shadow-2xl"
            >
              <dl class="divide-y divide-line/60 border-b border-line/60">
                <div v-for="(credits, nature) in stats.creditsByNature" :key="nature" class="flex items-baseline justify-between gap-3 py-2 first:pt-0">
                  <dt class="min-w-0 break-words text-base-content/80">{{ t(`academicCredits.${nature}`) }}</dt>
                  <dd class="font-semibold tabular-nums">{{ credits }}</dd>
                </div>
              </dl>
              <p class="mt-3 text-xs leading-relaxed text-base-content/65">{{ t('academicCredits.rule') }}</p>
            </PopoverContent>
          </PopoverPortal>
        </PopoverRoot>
      </template>
    </SectionHeader>
    <!-- 已选课程 -->
    <div class="group relative flex flex-col items-center justify-center rounded-xl border border-line/40 bg-base-200/40 p-2 text-center transition-colors duration-150 hover:bg-base-200/60">
      <span class="text-[10px] sm:text-[11px] font-medium text-base-content/65 leading-none">
        {{ t('schedule.statsCourses') }}
      </span>
      <div class="mt-1 flex items-baseline justify-center gap-0.5">
        <span class="text-base sm:text-lg font-extrabold tabular-nums tracking-tight leading-none text-base-content">
          {{ stats.courseCount }}
        </span>
        <span v-if="t('schedule.statsUnitCourse')" class="text-[10px] font-normal text-base-content/50">
          {{ t('schedule.statsUnitCourse') }}
        </span>
      </div>
    </div>

    <!-- 在修学分 -->
    <div class="group relative flex flex-col items-center justify-center rounded-xl border border-line/40 bg-base-200/40 p-2 text-center transition-colors duration-150 hover:bg-base-200/60">
      <span class="text-[10px] sm:text-[11px] font-medium text-base-content/65 leading-none">
        {{ t('schedule.statsCredit') }}
      </span>
      <div class="mt-1 flex items-baseline justify-center gap-0.5">
        <span class="text-base sm:text-lg font-extrabold tabular-nums tracking-tight leading-none text-base-content">
          {{ stats.totalCredit }}
        </span>
        <span v-if="t('schedule.statsUnitCredit')" class="text-[10px] font-normal text-base-content/50">
          {{ t('schedule.statsUnitCredit') }}
        </span>
      </div>
    </div>

    <!-- 总学时 -->
    <div class="group relative flex flex-col items-center justify-center rounded-xl border border-line/40 bg-base-200/40 p-2 text-center transition-colors duration-150 hover:bg-base-200/60">
      <span class="text-[10px] sm:text-[11px] font-medium text-base-content/65 leading-none">
        {{ t('schedule.statsHours') }}
      </span>
      <div class="mt-1 flex items-baseline justify-center gap-0.5">
        <span class="text-base sm:text-lg font-extrabold tabular-nums tracking-tight leading-none text-base-content">
          {{ stats.totalHours }}
        </span>
        <span v-if="t('schedule.statsUnitHour')" class="text-[10px] font-normal text-base-content/50">
          {{ t('schedule.statsUnitHour') }}
        </span>
      </div>
    </div>

    <!-- 冲突 -->
    <div
      class="group relative flex flex-col items-center justify-center rounded-xl border p-2 text-center transition-colors duration-150"
      :class="stats.conflictCount > 0 ? 'border-error/35 bg-error/10 text-error shadow-xs' : 'border-line/40 bg-base-200/40 hover:bg-base-200/60'"
    >
      <span
        class="text-[10px] sm:text-[11px] font-medium leading-none"
        :class="stats.conflictCount > 0 ? 'text-error font-semibold' : 'text-base-content/65'"
      >
        {{ t('schedule.statsConflicts') }}
      </span>
      <div class="mt-1 flex items-baseline justify-center gap-0.5">
        <AlertTriangle v-if="stats.conflictCount > 0" class="h-3 w-3 shrink-0 text-error self-center mr-0.5" />
        <span
          class="text-base sm:text-lg font-extrabold tabular-nums tracking-tight leading-none"
          :class="stats.conflictCount > 0 ? 'text-error' : 'text-base-content'"
        >
          {{ stats.conflictCount }}
        </span>
        <span
          v-if="t('schedule.statsUnitConflict')"
          class="text-[10px] font-normal"
          :class="stats.conflictCount > 0 ? 'text-error/70' : 'text-base-content/50'"
        >
          {{ t('schedule.statsUnitConflict') }}
        </span>
      </div>
    </div>
  </div>
</template>
