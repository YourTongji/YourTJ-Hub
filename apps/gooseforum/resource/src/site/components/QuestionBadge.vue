<script setup lang="ts">
import { CircleCheck, HelpCircle } from '@lucide/vue'
import { useI18n } from 'vue-i18n'

defineProps<{ solved?: boolean }>()
const { t } = useI18n()
</script>

<template>
  <span
    class="inline-flex h-5 shrink-0 items-center gap-1 whitespace-nowrap rounded-full px-1.5 text-[11px] font-semibold"
    :class="solved ? 'bg-emerald-700 text-white dark:bg-emerald-300 dark:text-emerald-950' : 'bg-success/15 text-success'"
    data-test="question-badge"
  >
    <CircleCheck v-if="solved" class="h-3 w-3" aria-hidden="true" />
    <HelpCircle v-else class="h-3 w-3" aria-hidden="true" />
    <span>{{ solved ? t('questionStatus.solved') : t('publish.contentTypes.question') }}</span>
  </span>
</template>
