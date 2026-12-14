<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { readInboxBlock, type InboxMessageView } from '@gooseforum/client'

const props = defineProps<{
  message: InboxMessageView
  attachmentNames?: Readonly<Record<string, string>>
  badgeNames?: Readonly<Record<string, string>>
}>()

const { t } = useI18n()
const blocks = computed(() => (props.message.blocks ?? []).map(block =>
  readInboxBlock(props.message.schemaVersion === 1 ? block : null),
))

function displayName(names: Readonly<Record<string, string>> | undefined, key: string) {
  return names && Object.hasOwn(names, key) ? names[key] : key
}
</script>

<template>
  <div class="min-w-0 break-words">
    <!-- Only the forum renderer's output is HTML. Block values are always text. -->
    <div class="gf-prose gf-prose-post" v-html="message.renderedHTML" />
    <template v-for="(block, index) in blocks" :key="index">
      <div v-if="block.type === 'badge_card'" class="mt-3 rounded-lg border border-line p-3">
        <p class="text-sm text-base-content/70">{{ t('inboxMail.badge') }}</p>
        <strong>{{ displayName(badgeNames, block.payload.badgeCode) }}</strong>
      </div>
      <section v-else-if="block.type === 'reward_bundle'" class="mt-3 rounded-lg border border-line p-3">
        <p class="text-sm text-base-content/70">{{ t('inboxMail.rewards') }}</p>
        <ul class="list-inside list-disc">
          <li v-for="key in block.payload.attachmentKeys" :key="key">{{ displayName(attachmentNames, key) }}</li>
        </ul>
      </section>
      <a v-else-if="block.type === 'action_card'" class="mt-3 inline-flex min-h-11 items-center font-medium text-primary underline" :href="block.payload.url">
        {{ block.payload.label }}
      </a>
      <p v-else class="mt-3 text-sm text-base-content/70">{{ t('inboxMail.unsupported') }}</p>
    </template>
  </div>
</template>
