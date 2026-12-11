<script setup lang="ts">
import { computed, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { Quote, Repeat2 } from '@lucide/vue'
import { PopoverContent, PopoverPortal, PopoverRoot, PopoverTrigger } from 'reka-ui'
import { formatNumber } from '@/runtime/format'

const props = withDefaults(defineProps<{
  topicId: number
  reposted?: boolean
  repostCount?: number
  acting?: boolean
  disabled?: boolean
  variant?: 'card' | 'bar' | 'bar-mobile'
}>(), {
  reposted: undefined,
  repostCount: 0,
  acting: false,
  disabled: false,
  variant: 'card',
})

const emit = defineEmits<{
  repost: []
  quote: []
}>()

const { t } = useI18n()
const open = ref(false)

const quoteUrl = computed(() => `/publish?quoteTopicId=${props.topicId}&type=2`)
const isDisabled = computed(() => props.acting || props.disabled)
const isActive = computed(() => props.reposted === true)

const triggerTitle = computed(() => (isActive.value ? t('topic.undoRepost') : t('topic.repost')))
const triggerAriaLabel = computed(() => `${triggerTitle.value} ${formatNumber(props.repostCount)}`)

const triggerClass = computed(() => {
  if (props.variant === 'bar') {
    return [
      'gf-button gf-button-sm rounded-full px-3 active:scale-95 transition-all',
      isActive.value
        ? 'bg-success/10 text-success font-medium hover:bg-success/15'
        : 'text-base-content/70 hover:bg-base-200 hover:text-base-content',
    ]
  }
  if (props.variant === 'bar-mobile') {
    return [
      'gf-button gf-button-sm rounded-full px-2.5 active:scale-95 transition-all',
      isActive.value
        ? 'bg-success/10 text-success font-medium hover:bg-success/15'
        : 'text-base-content/70 hover:bg-base-200 hover:text-base-content',
    ]
  }
  return [
    'inline-flex h-7 items-center gap-1.5 rounded-md px-2 transition-colors hover:bg-base-200 hover:text-base-content disabled:cursor-default disabled:opacity-60',
    isActive.value ? 'text-success hover:text-success' : '',
  ]
})

function handleRepostClick() {
  open.value = false
  emit('repost')
}

function handleQuoteClick() {
  open.value = false
  emit('quote')
}
</script>

<template>
  <PopoverRoot v-model:open="open">
    <PopoverTrigger as-child>
      <button
        type="button"
        data-test="repost-trigger"
        :class="triggerClass"
        :disabled="isDisabled"
        :aria-pressed="isActive"
        :title="triggerTitle"
        :aria-label="triggerAriaLabel"
        @click.stop
      >
        <Repeat2 :class="variant === 'bar-mobile' ? 'h-3.5 w-3.5 shrink-0' : 'h-4 w-4 shrink-0'" />
        <template v-if="variant === 'bar'">
          <span>{{ isActive ? t('topic.reposted') : t('topic.repost') }}</span>
          <span v-if="repostCount > 0" class="tabular-nums">{{ formatNumber(repostCount) }}</span>
        </template>
        <template v-else-if="variant === 'bar-mobile'">
          <span v-if="repostCount > 0" class="tabular-nums">{{ formatNumber(repostCount) }}</span>
        </template>
        <span v-else class="tabular-nums">{{ formatNumber(repostCount) }}</span>
      </button>
    </PopoverTrigger>

    <PopoverPortal>
      <PopoverContent
        side="bottom"
        align="start"
        :side-offset="6"
        :collision-padding="12"
        class="z-[70] min-w-[164px] rounded-2xl border border-line/60 bg-base-100/98 p-1.5 shadow-[0_12px_36px_-6px_rgba(0,0,0,0.14),0_4px_12px_-2px_rgba(0,0,0,0.06)] backdrop-blur-md outline-none animate-in fade-in-0 zoom-in-95 data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=closed]:zoom-out-95 duration-150"
        @click.stop
      >
        <div class="flex flex-col gap-0.5" role="menu">
          <button
            type="button"
            role="menuitem"
            data-test="repost-menu-repost"
            class="flex w-full cursor-pointer items-center gap-2.5 rounded-xl px-2.5 py-2 text-left text-xs font-medium transition-colors hover:bg-base-200/80 active:scale-[0.97] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/60 disabled:cursor-default disabled:opacity-60"
            :class="isActive ? 'text-success hover:text-success' : 'text-base-content/85'"
            :disabled="isDisabled"
            @click="handleRepostClick"
          >
            <Repeat2 class="h-4 w-4 shrink-0" />
            <span>{{ isActive ? t('topic.undoRepost') : t('topic.repost') }}</span>
          </button>

          <a
            :href="quoteUrl"
            role="menuitem"
            data-test="repost-menu-quote"
            class="flex w-full items-center gap-2.5 rounded-xl px-2.5 py-2 text-left text-xs font-medium text-base-content/85 transition-colors hover:bg-base-200/80 active:scale-[0.97] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/60"
            @click="handleQuoteClick"
          >
            <Quote class="h-4 w-4 shrink-0" />
            <span>{{ t('topic.quote') }}</span>
          </a>
        </div>
      </PopoverContent>
    </PopoverPortal>
  </PopoverRoot>
</template>
