<script setup lang="ts">
import { mailKey } from './model'
import type { InboxCampaignRecord, InboxCampaignSummary, InboxEditorOptions } from '@gooseforum/client'
import { onMounted, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { onBeforeRouteLeave } from 'vue-router'
import { ChevronRight, Mail, Plus, RefreshCw } from '@lucide/vue'
import { BasicPage } from '@/admin/components/global-layout'
import { Button } from '@/admin/components/ui/button'
import type { AdminPayload, ManageHomeProps } from '@/admin/types'
import CampaignEditor from './CampaignEditor.vue'
import { campaigns } from './api'

defineProps<{ payload: AdminPayload<ManageHomeProps> }>()
const { t, locale } = useI18n()
const editor = ref<InstanceType<typeof CampaignEditor>>()
const open = ref(false)
const options = ref<InboxEditorOptions>()
const record = ref<InboxCampaignRecord>()
const rows = ref<InboxCampaignSummary[]>([])
const cursor = ref(0)
const busy = ref(false)
const warning = ref('')
const notice = ref('')

async function load(id?: number, after = 0) {
  if (busy.value) return
  busy.value = true
  warning.value = ''
  try {
    if (id !== undefined) {
      const [meta, item] = await Promise.all([campaigns.options(), id ? campaigns.detail(id) : undefined])
      options.value = meta
      record.value = item
      open.value = true
    } else {
      const result = await campaigns.list(after)
      rows.value = after ? [...rows.value, ...result.items] : result.items
      cursor.value = result.nextCursor
    }
  } catch (error) {
    warning.value = error instanceof Error ? error.message : t('mailAdmin.error')
  } finally { busy.value = false }
}
function finish(name?: string) {
  notice.value = name ? t('mailAdmin.published', { name }) : ''
  open.value = false
  void load()
}

onMounted(() => load())
onBeforeRouteLeave(() => !editor.value?.dirty || window.confirm(t('mailAdmin.discardHelp')))
</script>

<template>
  <CampaignEditor v-if="open && options" ref="editor" :actor="payload.layout.viewer.id" :initial="record"
    :options="options" @close="finish()" @published="finish" />
  <BasicPage v-else :title="t('mailAdmin.title')" :description="t('mailAdmin.intro')">
    <template #actions>
      <Button variant="outline" :disabled="busy" :aria-label="t('mailAdmin.refresh')" @click="load()"><RefreshCw :class="{ 'animate-spin': busy }" /></Button>
      <Button :disabled="busy" @click="load(0)"><Plus />{{ t('mailAdmin.new') }}</Button>
    </template>
    <div class="grid min-w-0 gap-3">
      <p v-if="warning" role="alert" class="text-sm text-destructive">{{ warning }}</p>
      <p v-if="notice" role="status" class="text-sm">{{ notice }}</p>
      <div v-if="!rows.length && !warning" class="grid justify-items-center gap-3 rounded-lg border bg-card px-4 py-16 text-muted-foreground">
        <Mail class="size-8" /><p>{{ t(busy ? 'mailAdmin.loading' : 'mailAdmin.empty') }}</p>
      </div>
      <ul v-else class="min-w-0 divide-y overflow-hidden rounded-lg border bg-card">
        <li v-for="row in rows" :key="row.id">
          <button class="grid min-h-16 w-full grid-cols-[minmax(0,1fr)_auto] items-center gap-2 px-4 py-3 text-left hover:bg-muted focus-visible:ring-2 focus-visible:ring-inset md:grid-cols-[minmax(0,1fr)_8rem_10rem_1.25rem]"
            :disabled="busy" @click="load(row.id)">
            <span class="grid min-w-0 gap-1">
              <strong class="break-words text-sm">{{ row.name }}</strong>
              <span class="text-xs text-muted-foreground">#{{ row.id }} · {{ t(mailKey(row.scheduleType)) }} · {{ t('mailAdmin.revision', { n: row.revision }) }}</span>
            </span>
            <span class="text-sm font-medium">{{ t(mailKey('status_' + row.status)) }}</span>
            <time class="text-xs text-muted-foreground" :datetime="row.updatedAt">{{ new Date(row.updatedAt).toLocaleString(locale) }}</time>
            <ChevronRight class="size-4 justify-self-end text-muted-foreground" />
          </button>
        </li>
      </ul>
      <Button v-if="cursor" variant="outline" :disabled="busy" @click="load(undefined, cursor)">{{ t('mailAdmin.more') }}</Button>
    </div>
  </BasicPage>
</template>
