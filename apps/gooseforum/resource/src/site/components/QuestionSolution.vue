<script setup lang="ts">
import { ref } from 'vue'
import { CircleCheck, RotateCcw } from '@lucide/vue'
import { useI18n } from 'vue-i18n'
import { setTopicSolution } from '@/runtime/api'
import { publishQuestionState } from '@/site/utils/question-resolution'

const props = defineProps<{ topicId: number; solved?: boolean; canSetSolved?: boolean }>()
const emit = defineEmits<{ changed: [solved: boolean] }>()
const { t } = useI18n()
const saving = ref(false)
const error = ref('')

async function update() {
  if (!props.canSetSolved || saving.value) return
  const { topicId } = props
  const next = !props.solved
  saving.value = true
  error.value = ''
  try {
    if (!await setTopicSolution(topicId, next)) throw new Error(t('questionStatus.failed'))
    publishQuestionState(topicId, next)
    if (props.topicId === topicId) emit('changed', next)
  } catch (err) {
    if (props.topicId === topicId) error.value = err instanceof Error ? err.message : t('questionStatus.failed')
  } finally {
    saving.value = false
  }
}
</script>

<template>
  <div v-if="canSetSolved" class="mt-3 flex flex-wrap items-center gap-2">
    <button
      type="button"
      class="gf-button gf-button-sm"
      :class="solved ? 'gf-button-secondary' : 'gf-button-primary'"
      :disabled="saving"
      :aria-busy="saving"
      data-test="question-solution"
      @click="update"
    >
      <RotateCcw v-if="solved" class="h-4 w-4" aria-hidden="true" />
      <CircleCheck v-else class="h-4 w-4" aria-hidden="true" />
      {{ solved ? t('questionStatus.reopen') : t('questionStatus.markSolved') }}
    </button>
    <span v-if="error" role="alert" class="text-sm text-error">{{ error }}</span>
  </div>
</template>
