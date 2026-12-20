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
  <span class="inline-flex items-center gap-1.5">
    <label
      class="inline-flex cursor-pointer items-center gap-1 rounded-full border border-line px-2 py-0.5 text-[11px] font-semibold text-base-content/70 transition hover:border-success/50 hover:text-success"
      :class="checked ? 'border-success/60 bg-success/10 text-success' : ''"
      :title="t('questionStatus.solutionHint')"
    >
      <input
        type="checkbox"
        class="checkbox checkbox-xs checkbox-success"
        :checked="checked"
        :disabled="saving"
        data-test="post-solution-check"
        @change="toggle"
      />
      <span>{{ t('questionStatus.solutionCheck') }}</span>
    </label>
    <span v-if="error" role="alert" class="text-[11px] text-error">{{ error }}</span>
  </span>
</template>
