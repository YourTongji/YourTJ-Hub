<script setup lang="ts">
import { computed, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { ChevronDown } from '@lucide/vue'
import { PopoverRoot, PopoverTrigger, PopoverContent, PopoverPortal } from 'reka-ui'

const props = defineProps<{
  label: string
  options: { value: string; label: string }[]
  searchable?: boolean
}>()
const selected = defineModel<string[]>({ required: true })
const { t } = useI18n()
const query = ref('')
const visible = computed(() => props.options.filter(o =>
  o.label.toLowerCase().includes(query.value.trim().toLowerCase()),
))
const title = computed(() => props.options.filter(o => selected.value.includes(o.value))
  .map(o => o.label).join('、'))
</script>

<template>
  <PopoverRoot @update:open="query = ''">
    <PopoverTrigger
      class="group flex h-10 min-w-0 items-center justify-between gap-1 rounded-lg border px-3 text-sm transition-colors hover:border-primary/50 focus-visible:ring-2 focus-visible:ring-primary/25 data-[state=open]:border-primary"
      :class="selected.length ? 'border-primary/30 bg-primary/5 text-primary' : 'border-line bg-base-100'"
      :aria-label="label" :title="title || label"
    >
      <span class="truncate">{{ selected.length === 1 ? title : label }}</span>
      <span v-if="selected.length > 1" class="ml-auto rounded-full bg-primary px-1.5 text-xs text-white">{{ selected.length }}</span>
      <ChevronDown class="size-4 shrink-0 opacity-60 transition-transform group-data-[state=open]:rotate-180" />
    </PopoverTrigger>
    <PopoverPortal>
      <PopoverContent align="start" :side-offset="5" :collision-padding="10" :aria-label="label"
        class="gf-menu-surface z-[2110] flex max-h-[min(22rem,var(--reka-popover-content-available-height))] w-56 max-w-[90vw] flex-col rounded-xl border border-line bg-base-100 p-1.5 text-sm shadow-xl">
        <input v-if="searchable" v-model="query" :placeholder="t('schedule.selectSearchPlaceholder')"
          class="m-1 mb-2 shrink-0 rounded-lg border border-line bg-base-100 px-3 py-2 outline-none focus:border-primary" />
        <div class="min-h-0 overflow-y-auto overscroll-contain">
          <label v-for="o in visible" :key="o.value"
            class="flex cursor-pointer items-center gap-3 rounded-lg px-2.5 py-2 transition-colors hover:bg-base-200 has-[:checked]:bg-primary/10 has-[:checked]:text-primary">
            <input v-model="selected" type="checkbox" :value="o.value" class="size-4 shrink-0 cursor-pointer accent-primary" />
            {{ o.label }}
          </label>
          <p v-if="!visible.length" class="p-3 text-center opacity-60">{{ t('schedule.selectSearchEmpty') }}</p>
        </div>
        <button type="button" class="mt-1 border-t border-line py-2 text-primary disabled:opacity-40"
          :disabled="!selected.length" @click="selected = []; query = ''">{{ t('schedule.slotReset') }}</button>
      </PopoverContent>
    </PopoverPortal>
  </PopoverRoot>
</template>
