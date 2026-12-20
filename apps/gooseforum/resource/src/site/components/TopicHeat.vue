<script setup lang="ts">
import { ref } from 'vue'
import { Flame } from '@lucide/vue'
import { useI18n } from 'vue-i18n'
import type { components } from '@gooseforum/client'
import { getRewards, heatTopic } from '@/runtime/api'
import { receiptLabel } from '@/runtime/reward-labels'
import { createUuidV4 } from '@/runtime/uuid'

type Heat = components['schemas']['HeatTopicInput']
const props = defineProps<{ topicId: number; owner: number }>()
const { t } = useI18n()
const choices = [10, 50, 100] as const
const amount = ref<Heat['amount']>(10)
const open = ref(false)
const busy = ref(false)
const balance = ref<number>()
const pending = ref<Heat>()
const error = ref('')
const message = ref('')
const storageKey = `gf:promotion:${props.owner}:${props.topicId}`

function resume() {
  try {
    const saved = JSON.parse(sessionStorage.getItem(storageKey) ?? 'null')
    if (saved?.topicId === props.topicId && choices.includes(saved.amount) &&
      typeof saved.requestId === 'string' && /^[a-zA-Z0-9_-]{8,100}$/.test(saved.requestId)) {
      pending.value = { topicId: props.topicId, amount: saved.amount, requestId: saved.requestId }
      amount.value = saved.amount
    }
  } catch { /* Storage can be disabled. Retain the in-memory key. */ }
}

async function show() {
  open.value = true
  busy.value = true
  error.value = ''
  message.value = ''
  balance.value = undefined
  resume()
  try {
    const w = await getRewards()
    if (!w.eligible) error.value = t('rewards.inactive')
    else if (w.paused) error.value = t('rewards.paused')
    else {
      balance.value = w.balance
      if (pending.value) error.value = t('rewards.uncertain')
    }
  } catch {
    error.value = t('rewards.loadFailed')
  } finally {
    busy.value = false
  }
}

async function submit() {
  if (busy.value || balance.value == null) return
  busy.value = true
  error.value = ''
  try {
    pending.value ??= { amount: amount.value, topicId: props.topicId, requestId: createUuidV4() }
    try { sessionStorage.setItem(storageKey, JSON.stringify(pending.value)) } catch { /* private browsing */ }
    const result = await heatTopic(pending.value)
    pending.value = undefined
    try { sessionStorage.removeItem(storageKey) } catch { /* private browsing */ }
    message.value = t(receiptLabel(result.status))
    open.value = false
  } catch {
    error.value = t('rewards.uncertain')
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <div class="mt-3 text-sm">
    <button type="button" class="gf-button gf-button-sm gf-button-secondary" :disabled="busy" :aria-expanded="open" data-heat @click="open ? open = false : show()">
      <Flame class="size-4" aria-hidden="true" />{{ t('rewards.heat') }}
    </button>
    <span v-if="message" role="status" class="ms-2 font-medium text-primary">{{ message }}</span>
    <div v-if="open" class="mt-2 max-w-md space-y-3 rounded-lg border border-line p-3">
      <p class="text-xs leading-5 text-base-content/75">{{ t('rewards.heatInfo') }}</p>
      <template v-if="balance != null">
        <p>{{ t('rewards.wallet') }} <strong class="tabular-nums">{{ balance }}</strong></p>
        <div class="flex flex-wrap gap-2">
          <button v-for="n in choices" :key="n" type="button" :data-cost="n" :aria-pressed="amount === n" :disabled="busy || !!pending || n > balance" class="gf-button gf-button-sm" :class="n === amount ? 'gf-button-primary' : 'gf-button-secondary'" @click="amount = n">
            {{ t('rewards.amount', { n }) }}
          </button>
        </div>
        <p>{{ !pending && balance < amount ? t('rewards.declined') : t('rewards.heatQuestion', { n: amount }) }}</p>
      </template>
      <p v-if="error" role="alert" class="text-error">{{ error }}</p>
      <div class="flex flex-wrap gap-2">
        <button v-if="balance != null" type="button" :disabled="busy || (!pending && balance < amount)" class="gf-button gf-button-md gf-button-primary" data-confirm @click="submit">
          {{ t(pending ? 'rewards.retry' : 'rewards.confirm') }}
        </button>
        <button type="button" class="gf-button gf-button-md gf-button-secondary" :disabled="busy" @click="open = false">{{ t('rewards.cancel') }}</button>
      </div>
    </div>
  </div>
</template>
