<script setup lang="ts">
import type { InboxCampaignReceipt, InboxCampaignRecord, InboxPublisherReport, InboxReport } from '@gooseforum/client'
import { computed, onMounted, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { RefreshCw } from '@lucide/vue'
import { Button } from '@/admin/components/ui/button'
import { campaigns } from './api'
import { mailKey } from './model'
import { metricRows, reportKey } from './report'
import CampaignActions from './CampaignActions.vue'
import { AdminPermission, hasAdminPermission } from '@/admin/runtime/access'
import RecipientLookup from './RecipientLookup.vue'

const props = defineProps<{ record: InboxCampaignRecord }>()
const emit = defineEmits<{ changed: [r: InboxCampaignReceipt] }>()
const { t, locale } = useI18n()
const panel = ref<'metrics' | 'runs' | 'recipient'>('metrics')
const report = ref<InboxReport | InboxPublisherReport>()
const busy = ref(false)
const warning = ref('')
const inspect = hasAdminPermission(AdminPermission.Admin)
const full = computed(() => inspect && report.value && 'metrics' in report.value ? report.value : undefined)
const panels = computed(() => full.value ? ['metrics', 'runs', 'recipient'] as const : ['runs'] as const)
const counters = ['scanned', 'created', 'deduped', 'failed'] as const
const rows = computed(() => full.value ? metricRows(full.value.metrics) : [])
const percent = computed(() => new Intl.NumberFormat(locale.value, { style: 'percent', maximumFractionDigits: 1 }))
function date(value?: string) {
  return value ? new Date(value).toLocaleString(locale.value) : '—'
}

async function load(cursor = 0) {
  if (busy.value) return
  busy.value = true
  warning.value = ''
  try {
    const next = await campaigns.report(props.record.receipt.id, cursor)
    if (cursor && full.value && 'metrics' in next) next.runs = [...full.value.runs, ...next.runs]
    if (!inspect || !('metrics' in next)) panel.value = 'runs'
    report.value = next
    emit('changed', next.receipt)
  } catch (error) {
    warning.value = error instanceof Error ? error.message : t('mailAdmin.error')
  } finally { busy.value = false }
}

function changed(value: InboxCampaignReceipt) {
  if (report.value) report.value.receipt = value
  emit('changed', value)
  void load()
}

onMounted(() => load())
</script>

<template>
  <section class="grid min-w-0 gap-4 rounded-lg border bg-card p-4 text-sm sm:p-6" :aria-busy="busy">
    <header class="flex flex-wrap items-start justify-between gap-3">
      <div class="grid gap-1">
        <h2 class="text-lg font-semibold">{{ t('mailStats.title') }}</h2>
        <p v-if="report" class="flex flex-wrap gap-1.5">
          <strong>{{ t(mailKey('status_' + report.receipt.status)) }}</strong>
          <span v-if="report.receipt.retracted" class="text-destructive">{{ t('mailStats.retracted') }}</span>
          <span>· v{{ record.versionNo }} · #{{ report.receipt.messageVersionId }}</span>
        </p>
        <p v-if="full" class="text-muted-foreground">{{ t('mailStats.actors', { creator: full.createdBy, editor: full.updatedBy }) }}</p>
      </div>
      <Button variant="outline" :disabled="busy" @click="load()"><RefreshCw :class="{ 'animate-spin': busy }" />{{ t('mailStats.refresh') }}</Button>
    </header>
    <CampaignActions v-if="report" :receipt="report.receipt" :name="record.spec.name" :rewards="!!record.spec.attachments?.length"
      :disabled="busy" @changed="changed" />
    <p v-if="warning" role="alert" class="text-destructive">{{ warning }}</p>
    <p v-if="report" class="text-xs text-muted-foreground" role="status">{{ t('mailStats.asOf', { time: date(report.asOf) }) }}</p>
    <div class="flex flex-wrap gap-1 border-b pb-2">
      <Button v-for="key in panels" :key="key" :variant="panel === key ? 'secondary' : 'ghost'" :aria-pressed="panel === key" @click="panel = key">
        {{ t(reportKey(key)) }}
      </Button>
    </div>
    <RecipientLookup v-if="full && panel === 'recipient'" :id="record.receipt.id" />
    <template v-else-if="full && panel === 'metrics'">
      <div class="flex flex-wrap items-baseline gap-2">
        <strong class="text-3xl tabular-nums">{{ full.metrics.delivered.toLocaleString(locale) }}</strong>
        <span>{{ t('mailStats.delivered') }}</span>
      </div>
      <table class="w-full table-fixed text-left tabular-nums">
        <caption class="sr-only">{{ t('mailStats.metrics') }}</caption>
        <thead>
          <tr class="text-muted-foreground">
            <th scope="col" class="w-2/5 pb-2">{{ t('mailStats.metric') }}</th>
            <th scope="col" class="pb-2 text-right">{{ t('mailStats.units') }}</th>
            <th scope="col" class="pb-2 text-right">{{ t('mailStats.rate') }}</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="{ key, metric } in rows" :key="key" class="border-t">
            <th scope="row" class="py-2 pr-2 font-medium">{{ t(reportKey(key)) }}</th>
            <td class="text-right">{{ metric.count.toLocaleString(locale) }} / {{ metric.base.toLocaleString(locale) }}</td>
            <td class="text-right">{{ metric.rate == null ? '—' : percent.format(metric.rate) }}</td>
          </tr>
        </tbody>
      </table>
      <p class="text-xs leading-relaxed text-muted-foreground">{{ t('mailStats.bases') }}</p>
    </template>
    <template v-else-if="report">
      <p v-if="!report.runs.length" class="text-muted-foreground">{{ t('mailStats.noRuns') }}</p>
      <article v-for="run in report.runs" :key="run.number" class="grid gap-3 border-b pb-4">
        <h3 class="font-semibold">{{ t('mailStats.runNumber', { n: run.number }) }} · {{ t(reportKey('run_' + run.status)) }}</h3>
        <dl class="grid grid-cols-2 gap-3 tabular-nums lg:grid-cols-4">
          <div v-for="key in counters" :key="key">
            <dt>{{ t(reportKey(key)) }}</dt>
            <dd class="text-lg font-medium">{{ run[key].toLocaleString(locale) }}</dd>
          </div>
          <template v-if="full && 'cursor' in run">
          <div><dt>{{ t('mailStats.start') }}</dt><dd>{{ date(run.startedAt) }}</dd></div>
          <div><dt>{{ t('mailStats.finish') }}</dt><dd>{{ date(run.finishedAt) }}</dd></div>
          <div><dt>{{ t('mailStats.evaluation') }}</dt><dd>{{ date(run.evaluationAt) }}</dd></div>
          <div><dt>{{ t('mailStats.cursor') }}</dt><dd>{{ run.cursor || '—' }}</dd></div>
          </template>
        </dl>
        <p v-if="full && 'lastError' in run && run.lastError" class="text-destructive">{{ t(reportKey(run.lastError)) }}</p>
      </article>
      <Button v-if="full?.nextCursor" variant="outline" :disabled="busy" @click="load(full.nextCursor)">{{ t('mailAdmin.more') }}</Button>
    </template>
  </section>
</template>

<style scoped>
section { overflow-wrap: anywhere; }
dt { color: var(--muted-foreground); font-size: .75rem; }
</style>
