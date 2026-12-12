<script setup lang="ts">
import type { InboxAudiencePreview, InboxCampaignReceipt } from '@gooseforum/client'
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { mailKey, describeAudience, maximum, type MailDraft } from './model'

const props = defineProps<{ draft: MailDraft, audience: InboxAudiencePreview, receipt?: InboxCampaignReceipt, version?: number }>()
const { t, locale } = useI18n()
const estimate = computed(() => Math.min(props.audience.count, props.draft.maxRecipients || props.audience.count))
function dateText(value?: string) {
  return value ? new Date(value).toLocaleString(locale.value) : t('mailAdmin.notSet')
}
</script>

<template>
  <section class="grid min-w-0 gap-4 rounded-lg border bg-muted/30 p-4 text-sm" aria-live="polite">
    <div class="grid gap-2">
      <strong class="text-lg tabular-nums">{{ t('mailAdmin.matches', { count: audience.count }) }}</strong>
      <p class="break-words">{{ describeAudience(draft.audience, t) }}</p>
      <p>{{ t('mailAdmin.sample') }} · {{ audience.sample.join(', ') || t('mailAdmin.noSample') }}</p>
      <p class="text-muted-foreground">{{ t('mailAdmin.excluded', audience.excluded) }} · {{ dateText(audience.evaluationAt) }}</p>
    </div>
    <template v-if="receipt">
      <dl class="grid gap-4 border-t pt-4 sm:grid-cols-2">
        <div>
          <dt>{{ t('mailAdmin.version') }}</dt>
          <dd>{{ draft.message.title }} · v{{ version }} · #{{ receipt.messageVersionId }} · {{ t('mailAdmin.revision', { n: receipt.revision }) }}</dd>
        </div>
        <div>
          <dt>{{ t('mailAdmin.schedule') }}</dt>
          <dd>{{ t(mailKey(draft.scheduleType)) }} {{ draft.trigger?.event || '' }}
            {{ draft.scheduledAt ? dateText(draft.scheduledAt) : '' }}
          </dd>
        </div>
        <div>
          <dt>{{ t('mailAdmin.startsAt') }} / {{ t('mailAdmin.endsAt') }}</dt>
          <dd>{{ dateText(draft.startsAt) }} / {{ dateText(draft.endsAt) }}</dd>
        </div>
        <div><dt>{{ t('mailAdmin.expiresAt') }}</dt><dd>{{ dateText(draft.expiresAt) }}</dd></div>
        <div>
          <dt>{{ t('mailAdmin.presentation') }}</dt>
          <dd>{{ t(draft.presentation.popupEnabled ? 'mailAdmin.both' : 'mailAdmin.inboxOnly') }} · {{ t('mailAdmin.priority') }} {{ draft.priority }}</dd>
          <dd v-if="draft.presentation.popupEnabled">{{ t('mailAdmin.popupSummary', {
            delay: draft.presentation.popupDelaySeconds || 0, daily: draft.presentation.dailyLimit || 2,
            total: draft.presentation.maxImpressions || 3, days: draft.presentation.snoozeDays || 1,
          }) }}</dd>
        </div>
        <div><dt>{{ t('mailAdmin.cap') }}</dt><dd>{{ draft.maxRecipients || t('mailAdmin.unlimited') }}</dd></div>
        <div>
          <dt>{{ t('mailAdmin.rewards') }}</dt>
          <dd v-for="a in draft.attachments" :key="a.key">{{ a.name }} · {{ a.payload.badgeCode }} · {{ dateText(a.expiresAt) }}</dd>
          <dd v-if="!draft.attachments.length">{{ t('mailAdmin.noRewards') }}</dd>
        </div>
        <div>
          <dt>{{ t('mailAdmin.maximum') }}</dt>
          <dd class="text-base font-semibold">{{ maximum(draft) ?? t('mailAdmin.unlimited') }}</dd>
          <dd>{{ t('mailAdmin.estimate', { recipients: estimate, grants: estimate * draft.attachments.length }) }}</dd>
        </div>
      </dl>
      <p v-if="draft.scheduleType !== 'immediate'" class="text-muted-foreground">{{ t('mailAdmin.laterHelp') }}</p>
    </template>
  </section>
</template>

<style scoped>
dt { color: var(--muted-foreground); margin-bottom: .25rem; }
dd { overflow-wrap: anywhere; line-height: 1.55; }
</style>
