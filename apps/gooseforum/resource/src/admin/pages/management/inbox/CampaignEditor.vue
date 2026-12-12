<script setup lang="ts">
import { createUuidV4 } from '@/runtime/uuid'
import type {
  InboxAudiencePreview, InboxCampaignRecord, InboxEditorOptions, InboxMessageView, InboxTestReceipt,
} from '@gooseforum/client'
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { ArrowLeft, ArrowRight, Check, Loader2, Save, Send } from '@lucide/vue'
import { Button } from '@/admin/components/ui/button'
import AdminConfirmDialog from '@/admin/components/AdminConfirmDialog.vue'
import { BasicPage } from '@/admin/components/global-layout'
import { campaigns } from './api'
import CampaignReport from './CampaignReport.vue'
import { command, draftFor, mailKey, ownAudience, steps, validateDraft } from './model'
import InboxAudienceRule from './InboxAudienceRule.vue'
import MailContents from './MailContents.vue'
import MailDelivery from './MailDelivery.vue'
import MailPreview from './MailPreview.vue'
import MailSummary from './MailSummary.vue'

const props = defineProps<{ actor: number, initial?: InboxCampaignRecord, options: InboxEditorOptions }>()
const emit = defineEmits<{ close: [], published: [name: string] }>()
const { t } = useI18n()
const draft = ref(draftFor(props.actor, props.initial?.spec))
const receipt = ref(props.initial?.receipt)
const version = ref(props.initial?.versionNo ?? 1)
const step = ref(1)
const busy = ref(false)
const warning = ref('')
const notice = ref('')
const confirmExit = ref(false)
const confirmPublish = ref(false)
const audience = ref<InboxAudiencePreview>()
const message = ref<InboxMessageView>()
const test = ref<InboxTestReceipt>()
const fingerprint = computed(() => JSON.stringify(draft.value))
const saved = ref(fingerprint.value)
const dirty = computed(() => saved.value !== fingerprint.value)
const requestId = createUuidV4()
const frozen = computed(() => !!receipt.value && receipt.value.status !== 'draft')
const audienceKey = computed(() => JSON.stringify(draft.value.audience))
const currentStep = computed(() => steps[step.value - 1])
const storageKey = () => `inbox.composer.${props.actor}.${receipt.value?.id}`

watch(audienceKey, () => { audience.value = undefined }, { flush: 'sync' })
watch(fingerprint, () => {
  notice.value = ''
  test.value = undefined
  message.value = undefined
  confirmPublish.value = false
}, { flush: 'sync' })

function persistStep() {
  // Keep only the step locally. Never store message text, audience or samples.
  if (receipt.value && !frozen.value) {
    try { sessionStorage.setItem(storageKey(), String(step.value)) } catch { /* storage disabled */ }
  }
}
function leave(event: BeforeUnloadEvent) {
  if (!dirty.value) return
  event.preventDefault()
  event.returnValue = ''
}
onMounted(() => {
  window.addEventListener('beforeunload', leave)
  if (!receipt.value) return
  let target = 1
  if (!frozen.value) {
    try { target = Number(sessionStorage.getItem(storageKey())) || 1 } catch { /* storage disabled */ }
  }
  void go(frozen.value ? 7 : target)
})
onBeforeUnmount(() => window.removeEventListener('beforeunload', leave))
defineExpose({ dirty })

async function perform(action: () => Promise<void>) {
  if (busy.value) return
  busy.value = true
  warning.value = notice.value = ''
  try { await action() }
  catch (error) { warning.value = error instanceof Error ? error.message : t('mailAdmin.error') }
  finally { busy.value = false }
}

function checkDraft() {
  const problem = validateDraft(draft.value)
  if (problem) throw new Error(t(mailKey(problem)))
}

async function save() {
  if (frozen.value) return
  checkDraft()
  if (dirty.value || !receipt.value) {
    const json = fingerprint.value
    const spec = JSON.parse(json)
    const previous = receipt.value
    receipt.value = previous
      ? await campaigns.update(previous.id, previous.revision, spec)
      : await campaigns.create(requestId, spec)
    saved.value = json
    if (dirty.value) throw new Error(t('mailAdmin.changed'))
  }
  persistStep()
  notice.value = t('mailAdmin.saved')
}

async function previewAudience() {
  const key = audienceKey.value
  const result = await campaigns.audience(draft.value.audience)
  if (key !== audienceKey.value) throw new Error(t('mailAdmin.changed'))
  audience.value = result
}

async function go(target: number) {
  if (target < 1 || target > steps.length || busy.value) return
  await perform(async () => {
    if (target === 6 || target === 7) {
      if (!frozen.value) checkDraft()
      if (target === 7) {
        await save()
        const current = await campaigns.detail(receipt.value!.id)
        if (current.receipt.configHash !== receipt.value!.configHash || current.receipt.revision !== receipt.value!.revision)
          throw new Error(t('mailAdmin.changed'))
        version.value = current.versionNo
        await previewAudience()
      }
      message.value = await campaigns.message(draft.value.message)
    }
    step.value = target
    persistStep()
  })
}

function sendTest() {
  return perform(async () => {
    await save()
    test.value = await campaigns.test(command(receipt.value!))
    notice.value = t('mailAdmin.sent', { id: test.value.deliveryId })
  })
}

function publish() {
  confirmPublish.value = false
  return perform(async () => {
    if (!receipt.value || frozen.value || dirty.value || !audience.value || !message.value)
      throw new Error(t('mailAdmin.changed'))
    checkDraft()
    receipt.value = await campaigns.publish(command(receipt.value))
    try { sessionStorage.removeItem(storageKey()) } catch { /* storage disabled */ }
    emit('published', draft.value.name)
  })
}
function closeEditor() {
  if (dirty.value) confirmExit.value = true
  else emit('close')
}
</script>

<template>
  <BasicPage :title="frozen ? draft.name : t('mailAdmin.new')"
    :description="receipt ? '#' + receipt.id + ' · ' + t('mailAdmin.revision', { n: receipt.revision }) : t('mailAdmin.draftHelp')">
    <template #actions>
      <Button variant="outline" :disabled="busy" @click="closeEditor"><ArrowLeft />{{ t('mailAdmin.back') }}</Button>
      <Button v-if="!frozen" variant="outline" :disabled="busy" @click="perform(save)">
        <Save />{{ t('mailAdmin.save') }}<span v-if="dirty" aria-hidden="true">*</span>
      </Button>
    </template>
    <div class="grid min-w-0 gap-4" :aria-busy="busy">
      <nav v-if="!frozen" :aria-label="t('mailAdmin.steps')" class="grid grid-cols-2 gap-1.5 sm:grid-cols-4 xl:grid-cols-7">
        <button v-for="(key, i) in steps" :key="key" :disabled="busy" :aria-current="step === i + 1 ? 'step' : undefined"
          class="flex min-h-11 min-w-0 items-center gap-2 rounded-md border px-2 py-2 text-left text-sm focus-visible:ring-2"
          :class="step === i + 1 ? 'border-primary bg-primary text-primary-foreground' : 'bg-card hover:bg-muted'"
          @click="go(i + 1)">
          <span class="font-semibold tabular-nums">{{ i + 1 }}</span>{{ t(mailKey(key)) }}
        </button>
      </nav>
      <p v-if="warning" role="alert" class="rounded-md border border-destructive/40 p-3 text-sm text-destructive">{{ warning }}</p>
      <p v-if="notice" role="status" class="flex gap-2 text-sm"><Check class="size-4" />{{ notice }}</p>
      <CampaignReport v-if="frozen && initial" :record="initial" />
      <p v-if="frozen" class="text-sm text-muted-foreground">{{ t('mailAdmin.frozen') }}</p>
      <fieldset :disabled="busy" class="grid min-w-0 gap-5 rounded-lg border bg-card p-4 sm:p-6">
        <h2 class="text-lg font-semibold">{{ t(mailKey(frozen ? 'review' : currentStep)) }}</h2>
        <template v-if="!frozen">
          <MailContents v-if="step === 1" v-model="draft" :options="options" />
          <div v-if="step === 2" class="grid min-w-0 gap-4">
            <label class="mail-label">{{ t('mailAdmin.scope') }}
              <select class="mail-control" :value="draft.audience.kind"
                @change="draft.audience = ($event.target as HTMLSelectElement).value === 'all' ? { kind: 'all' } : ownAudience(actor)">
                <option value="filter">{{ t('mailAdmin.filtered') }}</option>
                <option value="all">{{ t('mailAdmin.everyone') }}</option>
              </select>
            </label>
            <template v-if="draft.audience.kind === 'filter'">
              <InboxAudienceRule v-model="draft.audience.payload.where" :fields="options.fields" :depth="0" />
              <label class="flex items-center gap-2 text-sm">
                <input v-model="draft.audience.payload.includeBots" type="checkbox">{{ t('mailAdmin.includeBots') }}
              </label>
            </template>
            <label class="mail-label">{{ t('mailAdmin.cap') }}
              <input v-model.number="draft.maxRecipients" class="mail-control max-w-72" type="number" min="0" max="9007199254740991">
              <span class="font-normal text-muted-foreground">{{ t('mailAdmin.zeroCap') }}</span>
            </label>
            <div><Button variant="outline" @click="perform(previewAudience)">{{ t('mailAdmin.calculate') }}</Button></div>
            <MailSummary v-if="audience" :draft="draft" :audience="audience" />
          </div>
          <MailDelivery v-if="step >= 3 && step <= 5" v-model="draft" :step="step" :options="options" />
        </template>
        <MailPreview v-if="(step === 6 || frozen) && message" :draft="draft" :options="options" :message="message" />
        <div v-if="step === 6 && !frozen" class="flex flex-wrap items-center gap-3">
          <Button variant="outline" @click="sendTest"><Send />{{ t('mailAdmin.test') }}</Button>
          <span class="text-sm text-muted-foreground">{{ t('mailAdmin.testHelp') }}</span>
        </div>
        <MailSummary v-if="step === 7 && receipt && audience" :draft="draft" :receipt="receipt" :audience="audience" :version="version" />
        <div v-if="!frozen" class="flex flex-wrap items-center justify-between gap-2 border-t pt-4">
          <Button variant="outline" :disabled="step === 1 || busy" @click="go(step - 1)"><ArrowLeft />{{ t('mailAdmin.previous') }}</Button>
          <Loader2 v-if="busy" class="size-4 animate-spin" />
          <Button v-if="step < 7" :disabled="busy" @click="go(step + 1)">{{ t('mailAdmin.next') }}<ArrowRight /></Button>
          <Button v-else :disabled="busy || dirty || !audience || !message" @click="confirmPublish = true"><Send />{{ t('mailAdmin.publish') }}</Button>
        </div>
      </fieldset>
    </div>
    <AdminConfirmDialog v-model:open="confirmExit" :title="t('mailAdmin.discard')" :description="t('mailAdmin.discardHelp')" @confirm="emit('close')" />
    <AdminConfirmDialog v-model:open="confirmPublish" :title="t('mailAdmin.publish')" :description="t('mailAdmin.confirm', { name: draft.name, count: audience?.count ?? 0 })"
      :confirm-text="t('mailAdmin.publish')" :loading="busy" @confirm="publish" />
  </BasicPage>
</template>

<style scoped>
:deep(.mail-label) {
  display: grid; gap: .4rem; min-width: 0; align-content: start;
  font-size: .875rem; font-weight: 500; overflow-wrap: anywhere;
}
:deep(.mail-control) {
  min-width: 0; width: 100%; border: 1px solid var(--input);
  color: var(--foreground); background-color: var(--background); border-radius: .5rem;
  padding: .55rem .7rem; font-size: .875rem; font-weight: 400; min-height: 2.5rem;
}
:deep(.mail-control:focus-visible) { outline: 2px solid var(--ring); outline-offset: 2px; }
:deep(input[type="checkbox"]) { inline-size: 1rem; block-size: 1rem; accent-color: var(--primary); }
@media (max-width: 640px) {
  :deep(.mail-control) { font-size: 1rem; min-height: 2.75rem; }
  :deep(button) { min-height: 2.75rem; }
}
</style>
