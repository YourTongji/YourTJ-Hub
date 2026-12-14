<script setup lang="ts">
import type { InboxEditorOptions } from '@gooseforum/client'
import { computed, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { Plus, X } from '@lucide/vue'
import { Button } from '@/admin/components/ui/button'
import { mailKey, attachBadge, localTime, maximum, removeAttachment, schedule, toIso, type MailDraft } from './model'

const props = defineProps<{ options: InboxEditorOptions, step: number }>()
const draft = defineModel<MailDraft>({ required: true })
const { t } = useI18n()
const selected = ref('')
const choice = computed(() => props.options.badges.find(b => b.code === selected.value))
const windows = ['startsAt', 'endsAt', 'expiresAt'] as const
function add() {
  if (!choice.value || draft.value.attachments.length >= 64) return
  attachBadge(draft.value, choice.value)
  selected.value = ''
}
function addBundle() {
  draft.value.message.blocks.push({ type: 'reward_bundle', payload: { attachmentKeys: draft.value.attachments.map(a => a.key) } })
}
function enablePopup(enabled: boolean) {
  draft.value.presentation = enabled
    ? { popupEnabled: true, popupDelaySeconds: 0, dailyLimit: 2, maxImpressions: 3, snoozeDays: 1 }
    : { popupEnabled: false }
}
</script>

<template>
  <div v-if="step === 3" class="grid gap-4">
    <label class="mail-label">{{ t('mailAdmin.scheduleType') }}
      <select class="mail-control" :value="draft.scheduleType" @change="schedule(draft, ($event.target as HTMLSelectElement).value as MailDraft['scheduleType'])">
        <option v-for="mode in ['immediate', 'scheduled', 'event']" :key="mode" :value="mode">{{ t(mailKey(mode)) }}</option>
      </select>
    </label>
    <label v-if="draft.scheduleType === 'scheduled'" class="mail-label">{{ t('mailAdmin.scheduledAt') }}
      <input type="datetime-local" class="mail-control" :value="localTime(draft.scheduledAt)"
        @input="draft.scheduledAt = toIso(($event.target as HTMLInputElement).value)">
    </label>
    <label v-if="draft.scheduleType === 'event'" class="mail-label">{{ t('mailAdmin.trigger') }}
      <select class="mail-control" :value="draft.trigger?.event" @change="schedule(draft, 'event')">
        <option value="user.signup">{{ t('mailAdmin.signup') }}</option>
        <option v-if="draft.trigger?.event === 'user.level_up'" value="user.level_up" disabled>user.level_up</option>
      </select>
      <span class="font-normal text-muted-foreground">{{ t('mailAdmin.eventHelp') }}</span>
    </label>
    <div class="grid gap-3 sm:grid-cols-2">
      <label v-for="field in windows" :key="field" class="mail-label">{{ t(mailKey(field)) }}
        <input type="datetime-local" class="mail-control" :value="localTime(draft[field])"
          @input="draft[field] = toIso(($event.target as HTMLInputElement).value)">
      </label>
    </div>
    <p class="text-sm text-muted-foreground">{{ t('mailAdmin.timeHelp') }} · {{ Intl.DateTimeFormat().resolvedOptions().timeZone }}</p>
  </div>

  <div v-else-if="step === 4" class="grid gap-4">
    <div class="grid gap-4 sm:grid-cols-2">
      <label class="mail-label">{{ t('mailAdmin.surface') }}
        <select class="mail-control" :value="draft.presentation.popupEnabled ? 'popup' : 'inbox'"
          @change="enablePopup(($event.target as HTMLSelectElement).value === 'popup')">
          <option value="inbox">{{ t('mailAdmin.inboxOnly') }}</option>
          <option value="popup">{{ t('mailAdmin.both') }}</option>
        </select>
      </label>
      <label class="mail-label">{{ t('mailAdmin.priority') }}
        <input v-model.number="draft.priority" type="number" class="mail-control" min="0" max="100">
      </label>
    </div>
    <div v-if="draft.presentation.popupEnabled" class="grid gap-4 sm:grid-cols-2">
      <label class="mail-label">{{ t('mailAdmin.delay') }}
        <input v-model.number="draft.presentation.popupDelaySeconds" class="mail-control" type="number" min="0" max="86400">
      </label>
      <label class="mail-label">{{ t('mailAdmin.snooze') }}
        <select v-model="draft.presentation.snoozeDays" class="mail-control">
          <option :value="1">{{ t('mailAdmin.oneDay') }}</option>
          <option :value="7">{{ t('mailAdmin.sevenDays') }}</option>
        </select>
      </label>
      <label class="mail-label">{{ t('mailAdmin.dailyLimit') }}
        <select v-model="draft.presentation.dailyLimit" class="mail-control">
          <option v-for="n in 2" :key="n" :value="n">{{ n }}</option>
        </select>
      </label>
      <label class="mail-label">{{ t('mailAdmin.maxViews') }}
        <select v-model="draft.presentation.maxImpressions" class="mail-control">
          <option v-for="n in 3" :key="n" :value="n">{{ n }}</option>
        </select>
      </label>
    </div>
    <p class="text-sm text-muted-foreground">{{ t('mailAdmin.frequencyHelp') }}</p>
  </div>

  <div v-else class="grid gap-4">
    <div class="flex flex-wrap items-end gap-3">
      <label class="mail-label flex-[1_1_12rem]">{{ t('mailAdmin.badge') }}
        <select v-model="selected" class="mail-control">
          <option value="">{{ t('mailAdmin.pickBadge') }}</option>
          <option v-for="badge in options.badges" :key="badge.code" :value="badge.code">{{ badge.name }} · {{ badge.code }}</option>
        </select>
      </label>
      <Button variant="outline" :disabled="!choice || draft.attachments.length >= 64" @click="add"><Plus />{{ t('mailAdmin.attach') }}</Button>
    </div>
    <p v-if="!draft.attachments.length" class="text-sm text-muted-foreground">{{ t('mailAdmin.noRewards') }}</p>
    <div v-for="row in draft.attachments" :key="row.key" class="flex flex-wrap items-end gap-3 border-t pt-4">
      <div class="min-w-0 flex-[1_1_8rem] break-words">
        <strong>{{ row.name }}</strong>
        <p class="text-xs text-muted-foreground">{{ row.key }} · {{ row.payload.badgeCode }}</p>
      </div>
      <label class="mail-label flex-[1_1_12rem]">{{ t('mailAdmin.deadline') }}
        <input class="mail-control" type="datetime-local" :value="localTime(row.expiresAt)"
          @input="row.expiresAt = toIso(($event.target as HTMLInputElement).value)">
      </label>
      <Button size="icon" variant="ghost" :aria-label="t('mailAdmin.remove')" @click="removeAttachment(draft, row.key)"><X /></Button>
    </div>
    <div v-if="draft.attachments.length">
      <Button variant="outline" :disabled="draft.message.blocks.length >= 64 || draft.message.blocks.some(b => b.type === 'reward_bundle')" @click="addBundle">
        <Plus />{{ t('mailAdmin.rewardBundle') }}
      </Button>
    </div>
    <p class="border-t pt-4 text-sm">{{ t('mailAdmin.maximum') }} <strong>{{ maximum(draft) ?? t('mailAdmin.unlimited') }}</strong></p>
  </div>
</template>
