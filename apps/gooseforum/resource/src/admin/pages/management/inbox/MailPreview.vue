<script setup lang="ts">
import '@/admin/styles/inbox-prose.css'
import type { InboxEditorOptions, InboxMessageView } from '@gooseforum/client'
import { computed, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { Button } from '@/admin/components/ui/button'
import InboxMessageBody from '@/components/InboxMessageBody.vue'
import { mailKey, type MailDraft } from './model'

const props = defineProps<{ draft: MailDraft, message: InboxMessageView, options: InboxEditorOptions }>()
const { t } = useI18n()
const modes = ['desktop', 'mobile', 'popup', 'inbox'] as const
const mode = ref<typeof modes[number]>('desktop')
const names = computed(() => Object.fromEntries(props.options.badges.map(b => [b.code, b.name])))
const attachments = computed(() => Object.fromEntries(props.draft.attachments.map(a => [a.key, names.value[a.payload.badgeCode] ?? a.name])))
</script>

<template>
  <div class="grid min-w-0 gap-4">
    <div class="flex flex-wrap gap-2">
      <Button v-for="v in modes" :key="v" :variant="v === mode ? 'default' : 'outline'" :aria-pressed="mode === v" @click="mode = v">{{ t(mailKey(v)) }}</Button>
    </div>
    <div class="min-w-0 rounded-lg border bg-muted/50 p-2 sm:p-5">
      <article class="mx-auto min-w-0 overflow-hidden rounded-lg border bg-card p-4 break-words"
        :class="{ 'max-w-[375px]': mode === 'mobile', 'max-w-md shadow-md': mode === 'popup' }"
        @click.capture="($event.target as Element).closest('a') && $event.preventDefault()">
        <p class="mb-2 text-xs text-muted-foreground">{{ t('mailAdmin.official') }}</p>
        <h3 class="mb-3 text-lg font-semibold">{{ message.title }}</h3>
        <p v-if="mode === 'inbox'" class="text-sm text-muted-foreground">{{ message.summary }}</p>
        <div v-else class="max-h-[55dvh] overflow-auto">
          <InboxMessageBody :message="message" :badge-names="names" :attachment-names="attachments" />
          <ul v-if="draft.attachments.length" class="mt-5 grid gap-1 border-t pt-3">
            <li v-for="a in draft.attachments" :key="a.key">{{ t('mailAdmin.badge') }} · {{ attachments[a.key] }} × 1</li>
          </ul>
        </div>
      </article>
    </div>
  </div>
</template>
