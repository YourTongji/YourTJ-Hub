<script setup lang="ts">
import { ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { setPostSolution } from '@/runtime/api'

const props = defineProps<{ postId: number; checked: boolean }>()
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
  saving.value = true
  error.value = ''
  try {
    const result = await setPostSolution(props.postId, next)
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
  <span class="inline-flex items-center">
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
    <span v-if="error" role="alert" class="ms-1 text-[11px] text-error">{{ error }}</span>
  </span>
</template>
