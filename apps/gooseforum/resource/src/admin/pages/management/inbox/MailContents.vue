<script setup lang="ts">
import type { InboxEditorOptions } from '@gooseforum/client'
import { defineAsyncComponent, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { ArrowDown, ArrowUp, Plus, X } from '@lucide/vue'
import { Button } from '@/admin/components/ui/button'
import { mailKey, type MailDraft } from './model'

const Vditor = defineAsyncComponent(() => import('@/site/components/VditorOfficial.vue'))
const props = defineProps<{ options: InboxEditorOptions }>()
const draft = defineModel<MailDraft>({ required: true })
const { t } = useI18n()
const plain = ref(false)

function insert(type: string) {
  const blocks = draft.value.message.blocks
  if (blocks.length >= 64) return
  if (type === 'action_card') blocks.push({ type, payload: { label: '', url: '/' } })
  if (type === 'badge_card' && props.options.badges.length)
    blocks.push({ type, payload: { badgeCode: props.options.badges[0].code } })
  if (type === 'reward_bundle' && draft.value.attachments.length)
    blocks.push({ type, payload: { attachmentKeys: draft.value.attachments.map(a => a.key) } })
}
function move(index: number, delta: number) {
  const blocks = draft.value.message.blocks
  blocks.splice(index + delta, 0, ...blocks.splice(index, 1))
}
</script>

<template>
  <div class="grid min-w-0 gap-4">
    <div class="grid gap-4 md:grid-cols-[2fr_1fr]">
      <label class="mail-label">{{ t('mailAdmin.name') }}
        <input v-model="draft.name" class="mail-control" maxlength="128" required>
      </label>
      <label class="mail-label">{{ t('mailAdmin.sender') }}
        <input class="mail-control bg-muted" readonly :value="t('mailAdmin.official')">
      </label>
    </div>
    <label class="mail-label">{{ t('mailAdmin.subject') }}
      <input v-model="draft.message.title" class="mail-control" maxlength="255" required>
    </label>
    <label class="mail-label">{{ t('mailAdmin.summary') }}
      <input v-model="draft.message.summary" class="mail-control" maxlength="500">
    </label>
    <div class="flex flex-wrap items-center justify-between gap-2">
      <h3 class="text-sm font-medium">{{ t('mailAdmin.body') }}</h3>
      <Button variant="ghost" size="sm" @click="plain = !plain">{{ t(plain ? 'mailAdmin.rich' : 'mailAdmin.raw') }}</Button>
    </div>
    <textarea v-if="plain" v-model="draft.message.bodyMarkdown" class="mail-control min-h-44 font-mono"
      :aria-label="t('mailAdmin.body')" rows="9" />
    <div v-else class="min-w-0">
      <Vditor v-model="draft.message.bodyMarkdown" :placeholder="t('mailAdmin.body')" :height="280"
        hide-upload compact slim-mobile @error="plain = true" />
    </div>
    <div class="flex flex-wrap items-center gap-2 border-t pt-4">
      <span class="mr-2 font-medium">{{ t('mailAdmin.blocks') }}</span>
      <Button variant="outline" :disabled="!options.badges.length" @click="insert('badge_card')"><Plus />{{ t('mailAdmin.badgeCard') }}</Button>
      <Button variant="outline" @click="insert('action_card')"><Plus />{{ t('mailAdmin.actionCard') }}</Button>
      <Button variant="outline" :disabled="!draft.attachments.length" @click="insert('reward_bundle')"><Plus />{{ t('mailAdmin.rewardBundle') }}</Button>
    </div>
    <p class="text-sm text-muted-foreground">{{ t('mailAdmin.blockHelp') }}</p>
    <div v-for="(block, index) in draft.message.blocks" :key="index" class="grid gap-3 rounded-md border p-3">
      <div class="flex items-center gap-1">
        <strong class="mr-auto text-sm">{{ t(mailKey(block.type)) }}</strong>
        <Button variant="ghost" size="icon" :aria-label="t('mailAdmin.up')" :disabled="!index" @click="move(index, -1)"><ArrowUp /></Button>
        <Button variant="ghost" size="icon" :aria-label="t('mailAdmin.down')" :disabled="index === draft.message.blocks.length - 1" @click="move(index, 1)"><ArrowDown /></Button>
        <Button variant="ghost" size="icon" :aria-label="t('mailAdmin.remove')" @click="draft.message.blocks.splice(index, 1)"><X /></Button>
      </div>
      <label v-if="block.type === 'badge_card'" class="mail-label">{{ t('mailAdmin.badge') }}
        <select v-model="block.payload.badgeCode" class="mail-control">
          <option v-for="b in options.badges" :key="b.code" :value="b.code">{{ b.name }} · {{ b.code }}</option>
        </select>
      </label>
      <div v-else-if="block.type === 'action_card'" class="grid gap-3 md:grid-cols-2">
        <label class="mail-label">{{ t('mailAdmin.linkLabel') }}<input v-model="block.payload.label" class="mail-control" maxlength="80"></label>
        <label class="mail-label">{{ t('mailAdmin.linkPath') }}<input v-model="block.payload.url" class="mail-control" placeholder="/topics/123"></label>
      </div>
      <div v-else-if="block.type === 'reward_bundle'" class="flex flex-wrap gap-4">
        <label v-for="a in draft.attachments" :key="a.key" class="flex items-center gap-2">
          <input v-model="block.payload.attachmentKeys" :value="a.key" type="checkbox">
          {{ a.name }}
        </label>
      </div>
    </div>
  </div>
</template>
