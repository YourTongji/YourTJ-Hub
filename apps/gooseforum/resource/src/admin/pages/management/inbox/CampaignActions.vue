<script setup lang="ts">
import type { InboxCampaignReceipt, InboxConfirmation, InboxPrepare } from '@gooseforum/client'
import { computed, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { AdminPermission, hasAdminPermission } from '@/admin/runtime/access'
import AdminConfirmDialog from '@/admin/components/AdminConfirmDialog.vue'
import { Button } from '@/admin/components/ui/button'
import { campaigns } from './api'
import { command } from './model'

type Action = InboxPrepare['action']
const props = defineProps<{ receipt: InboxCampaignReceipt, name: string, rewards: boolean, disabled?: boolean }>()
const emit = defineEmits<{ changed: [value: InboxCampaignReceipt] }>()
const { t } = useI18n()
const busy = ref(false)
const warning = ref('')
const review = ref<{ action: Action, receipt: InboxCampaignReceipt, check: InboxConfirmation }>()
const admin = hasAdminPermission(AdminPermission.Admin)
const publisher = hasAdminPermission(AdminPermission.SiteManager)
const available = computed<Action[]>(() => {
  const r = props.receipt
  if (r.retracted || !publisher || (props.rewards && !admin)) return []
  if (r.status === 'draft') return ['publish']
  const choices: Action[] = []
  if (r.status === 'running' || r.status === 'scheduled') choices.push('pause')
  // Prepare rechecks the run, retention window and queue before issuing a token.
  if (r.status === 'paused' || r.status === 'failed') choices.push('resume')
  if (choices.length) choices.push('cancel')
  if (admin) choices.push('retract')
  return choices
})
const description = computed(() => {
  if (!review.value) return ''
  const { action, check } = review.value
  const summary = t('mailControl.scope', {
    name: props.name, count: check.estimatedRecipients, grants: check.estimatedGrants,
    cap: check.maxRecipients || t('mailAdmin.unlimited'),
  })
  return summary + ' ' + t(`mailControl.help_${action}`)
})

watch(() => [props.receipt.revision, props.receipt.configHash, props.disabled], () => {
  review.value = undefined
  warning.value = ''
})

async function prepare(action: Action) {
  if (busy.value || props.disabled || !available.value.includes(action)) return
  busy.value = true
  warning.value = ''
  const receipt = props.receipt
  try {
    const check = await campaigns.prepare({ ...command(receipt), action })
    if (props.disabled || receipt.revision !== props.receipt.revision || receipt.configHash !== props.receipt.configHash)
      throw new Error(t('mailAdmin.changed'))
    review.value = { action, receipt, check }
  } catch (error) {
    warning.value = error instanceof Error ? error.message : t('mailAdmin.error')
  } finally { busy.value = false }
}

async function submit() {
  if (!review.value || busy.value || props.disabled) return
  const { action, receipt, check } = review.value
  busy.value = true
  try {
    if (Date.parse(check.expiresAt) <= Date.now()) throw new Error(t('mailControl.expired'))
    const result = await campaigns.decide(action, { ...command(receipt), token: check.token })
    emit('changed', result)
  } catch (error) {
    warning.value = error instanceof Error ? error.message : t('mailAdmin.error')
  } finally {
    review.value = undefined
    busy.value = false
  }
}
</script>

<template>
  <div class="flex min-w-0 flex-wrap items-center gap-2">
    <p v-if="receipt.status === 'draft' && !available.length" class="text-sm text-muted-foreground">
      {{ t(rewards ? 'mailControl.needsAdmin' : 'mailControl.needsPublisher') }}
    </p>
    <Button v-for="action in available" :key="action" :disabled="busy || disabled"
      :variant="action === 'publish' ? 'default' : action === 'retract' ? 'destructive' : 'outline'"
      @click="prepare(action)">
      {{ t(`mailControl.${action}`) }}
    </Button>
    <p v-if="warning" role="alert" class="w-full text-sm text-destructive">{{ warning }}</p>
    <AdminConfirmDialog v-if="review" :open="true" :loading="busy" :cancel-text="t('mailControl.goBack')"
      :title="t(`mailControl.${review.action}`)" :description="description" :confirm-text="t(`mailControl.${review.action}`)"
      @update:open="value => { if (!value && !busy) review = undefined }" @confirm="submit" />
  </div>
</template>
