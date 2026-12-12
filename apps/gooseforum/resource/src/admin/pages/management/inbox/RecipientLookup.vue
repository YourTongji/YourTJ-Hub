<script setup lang="ts">
import type { InboxRecipientReport } from '@gooseforum/client'
import { ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { Search } from '@lucide/vue'
import { Button } from '@/admin/components/ui/button'
import { campaigns } from './api'
import { recipientQuery, reportKey } from './report'

const props = defineProps<{ id: number }>()
const { t, locale } = useI18n()
const by = ref<'userId' | 'username'>('userId')
const term = ref('')
const busy = ref(false)
const warning = ref('')
const result = ref<InboxRecipientReport>()

watch([term, by], () => {
  result.value = undefined
  warning.value = ''
}, { flush: 'sync' })

function date(value?: string) {
  return value ? new Date(value).toLocaleString(locale.value) : '—'
}
async function lookup(cursor = 0) {
  if (busy.value) return
  const q = recipientQuery(props.id, by.value, term.value)
  if (!cursor) result.value = undefined
  if (!q) { warning.value = t('mailStats.invalid'); return }
  busy.value = true
  warning.value = ''
  try {
    const next = await campaigns.recipient({ ...q, cursor })
    if (cursor && result.value && result.value.userId === next.userId)
      next.deliveries = [...result.value.deliveries, ...next.deliveries]
    result.value = next
  } catch (error) {
    warning.value = error instanceof Error ? error.message : t('mailAdmin.error')
  } finally { busy.value = false }
}
</script>

<template>
  <div class="grid min-w-0 gap-3" :aria-busy="busy">
    <form class="grid gap-2 sm:grid-cols-[auto_minmax(0,1fr)_auto]" @submit.prevent="lookup()">
      <select v-model="by" class="mail-control" :disabled="busy" :aria-label="t('mailStats.searchBy')">
        <option value="userId">{{ t('mailStats.uid') }}</option>
        <option value="username">{{ t('mailStats.username') }}</option>
      </select>
      <input v-model="term" class="mail-control" :disabled="busy" :aria-label="t('mailStats.exact')" :placeholder="t('mailStats.exact')"
        autocomplete="off" :inputmode="by === 'userId' ? 'numeric' : 'text'" required>
      <Button type="submit" :disabled="busy"><Search />{{ t('mailStats.search') }}</Button>
    </form>
    <p v-if="warning" role="alert" class="text-destructive">{{ warning }}</p>
    <template v-if="result">
      <div class="grid gap-1" role="status">
        <h3 class="font-semibold">{{ result.username }} · #{{ result.userId }}</h3>
        <p>{{ t(reportKey(result.audience)) }} · {{ date(result.evaluatedAt) }}</p>
        <p class="text-xs text-muted-foreground">{{ t('mailStats.eligibility') }}</p>
      </div>
      <p v-if="!result.deliveries.length">{{ t('mailStats.noDelivery') }}</p>
      <article v-for="item in result.deliveries" :key="item.id" class="grid gap-2 border-t pt-3">
        <h4 class="font-semibold">#{{ item.id }} · {{ t(reportKey('delivery_' + item.status)) }} · {{ date(item.createdAt) }}</h4>
        <dl class="grid gap-2 sm:grid-cols-2 lg:grid-cols-3">
          <div><dt>{{ t('mailStats.origin') }}</dt><dd>{{ t(reportKey('source_' + item.source)) }} · #{{ item.runId }} / #{{ item.versionId }}</dd></div>
          <div><dt>{{ t('mailStats.read') }}</dt><dd>{{ item.isRead ? date(item.readAt) : t('mailStats.unread') }} {{ item.archived ? t('mailStats.archived') : '' }}</dd></div>
          <div>
            <dt>{{ t('mailStats.placement') }}</dt>
            <dd>{{ t(reportKey('popup_' + item.popupState)) }} {{ item.snoozeUntil ? date(item.snoozeUntil) : '' }}</dd>
          </div>
          <div><dt>{{ t('mailStats.firstPopup') }}</dt><dd>{{ date(item.firstImpressionAt) }}</dd></div>
          <div><dt>{{ t('mailStats.cta') }}</dt><dd>{{ date(item.firstCtaAt) }}</dd></div>
          <div><dt>{{ t('mailStats.claimStatus') }}</dt><dd>{{ t(reportKey('claim_' + item.claimState)) }}</dd></div>
        </dl>
        <ul v-if="item.claims.length" class="divide-y rounded-md border px-3">
          <li v-for="claim in item.claims" :key="claim.key" class="grid gap-1 py-2">
            <p>{{ claim.key }} · {{ t(reportKey('claim_' + claim.status)) }} {{ claim.grantedAt ? date(claim.grantedAt) : '' }}</p>
            <code class="text-xs">{{ claim.sourceKey }}</code>
            <p v-if="claim.lastError" class="text-destructive">{{ t(reportKey(claim.lastError)) }}</p>
          </li>
        </ul>
      </article>
      <Button v-if="result.nextCursor" variant="outline" :disabled="busy" @click="lookup(result.nextCursor)">{{ t('mailAdmin.more') }}</Button>
    </template>
  </div>
</template>

<style scoped>
dt { color: var(--muted-foreground); font-size: .75rem; }
</style>
