<script setup lang="ts">
import { ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { setPostSolution } from '@/runtime/api'
import { enqueueSolutionWrite } from '@/site/utils/question-resolution'

const props = defineProps<{ topicId: number; postId: number; checked: boolean }>()
const emit = defineEmits<{ changed: [isSolution: boolean, topicSolved: boolean] }>()
const { t } = useI18n()
const saving = ref(false)
const error = ref('')

async function toggle(event: Event) {
  const input = event.target as HTMLInputElement
  if (saving.value) {
    input.checked = props.checked
    return
  }
  const next = input.checked
  const topicId = props.topicId
  saving.value = true
  error.value = ''
  try {
    const result = await enqueueSolutionWrite(topicId, () => setPostSolution(props.postId, next))
    if (result.topicId !== topicId) throw new Error(t('questionStatus.failed'))
    emit('changed', next, result.solved)
  } catch (err) {
    input.checked = props.checked
    error.value = err instanceof Error ? err.message : t('questionStatus.failed')
  } finally {
    saving.value = false
  }
}
</script>

<template>
  <span class="relative inline-flex items-center">
    <label
      class="inline-flex h-7 w-7 shrink-0 cursor-pointer items-center justify-center rounded-md transition focus-within:ring-2 focus-within:ring-primary focus-within:ring-offset-2 hover:bg-success/10 sm:h-8 sm:w-8"
      :class="checked ? 'bg-success/10 text-success' : 'text-icon-muted hover:text-success'"
      :title="checked ? t('questionStatus.solutionUnmark') : t('questionStatus.solutionMark')"
    >
      <input
        type="checkbox"
        class="checkbox checkbox-xs checkbox-success"
        :checked="checked"
        :disabled="saving"
        :aria-label="checked ? t('questionStatus.solutionUnmark') : t('questionStatus.solutionMark')"
        data-test="post-solution-check"
        @change="toggle"
      />
    </label>
    <span
      v-if="error"
      role="alert"
      class="absolute right-0 top-full z-20 mt-1 whitespace-nowrap rounded-md border border-error/30 bg-base-100 px-2 py-0.5 text-[11px] text-error shadow-sm"
    >{{ error }}</span>
  </span>
</template>
