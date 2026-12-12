<script setup lang="ts">
import type { InboxAudienceNode } from '@gooseforum/client'
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { Plus, X } from '@lucide/vue'
import { Button } from '@/admin/components/ui/button'
import { mailKey, fieldLabel, localTime, parseValue, type AudienceField, type Condition } from './model'

const props = defineProps<{ fields: AudienceField[], depth: number }>()
const node = defineModel<InboxAudienceNode>({ required: true })
const { t } = useI18n()
const children = computed(() => 'all' in node.value ? node.value.all : 'any' in node.value ? node.value.any : [])
const field = computed(() => {
  const condition = node.value
  return 'field' in condition ? props.fields.find(f => f.key === condition.field) : undefined
})
function addLeaf(): Condition {
  return { field: 'user_id', op: 'eq', value: '' }
}
function changeField(key: string, operator?: string) {
  const entry = props.fields.find(f => f.key === key)
  if (!entry) return
  const op = operator ?? entry.operators[0]
  node.value = {
    field: key as Condition['field'],
    op: op as Condition['op'],
    value: entry.type === 'bool' ? true : entry.type === 'actor' ? 'human' : op === 'in' ? [] : '',
  }
}
function updateValue(raw: string) {
  if (field.value && 'field' in node.value) node.value.value = parseValue(field.value, node.value.op, raw)
}
function groupAs(mode: string) {
  const rows = 'field' in node.value ? [node.value, addLeaf()] : children.value
  node.value = mode === 'any' ? { any: rows } : { all: rows }
}
function remove(index: number) {
  children.value.splice(index, 1)
  if (children.value.length === 1) node.value = children.value[0]
}
</script>

<template>
  <div v-if="'field' in node" class="flex min-w-0 flex-wrap items-end gap-2">
    <label class="mail-label flex-[2_1_9rem]">{{ t('mailAdmin.field') }}
      <select class="mail-control" :value="node.field" @change="changeField(($event.target as HTMLSelectElement).value)">
        <option v-for="f in fields" :key="f.key" :value="f.key">{{ fieldLabel(f.key, t) }}</option>
      </select>
    </label>
    <label class="mail-label flex-[1_1_7rem]">{{ t('mailAdmin.operator') }}
      <select class="mail-control" :value="node.op" @change="changeField(node.field, ($event.target as HTMLSelectElement).value)">
        <option v-for="op in field?.operators" :key="op" :value="op">{{ t(mailKey('op_' + op)) }}</option>
      </select>
    </label>
    <label class="mail-label flex-[2_1_10rem]">{{ node.op === 'in' ? t('mailAdmin.csv') : t('mailAdmin.value') }}
      <select v-if="field?.type === 'bool'" v-model="node.value" class="mail-control">
        <option :value="true">{{ t('mailAdmin.yes') }}</option>
        <option :value="false">{{ t('mailAdmin.no') }}</option>
      </select>
      <select v-else-if="field?.type === 'actor'" v-model="node.value" class="mail-control">
        <option value="human">{{ t('mailAdmin.human') }}</option>
        <option value="bot">{{ t('mailAdmin.bot') }}</option>
      </select>
      <input v-else-if="field?.type === 'time' && node.op !== 'within_days'" class="mail-control" type="datetime-local"
        :value="localTime(String(node.value))" @input="updateValue(($event.target as HTMLInputElement).value)">
      <input v-else class="mail-control" :value="Array.isArray(node.value) ? node.value.join(',') : node.value"
        @input="updateValue(($event.target as HTMLInputElement).value)">
    </label>
    <Button v-if="depth < 3" variant="outline" @click="groupAs('all')">
      <Plus />{{ t('mailAdmin.condition') }}
    </Button>
  </div>
  <fieldset v-else class="min-w-0 space-y-3 border-l-2 pl-3">
    <legend class="px-1 text-sm font-medium">{{ t('mailAdmin.group') }}</legend>
    <div class="flex flex-wrap items-center gap-2">
      <select class="mail-control max-w-48" :aria-label="t('mailAdmin.group')" :value="'all' in node ? 'all' : 'any'"
        @change="groupAs(($event.target as HTMLSelectElement).value)">
        <option value="all">{{ t('mailAdmin.and') }}</option>
        <option value="any">{{ t('mailAdmin.or') }}</option>
      </select>
      <Button variant="outline" @click="children.push(addLeaf())"><Plus />{{ t('mailAdmin.condition') }}</Button>
    </div>
    <div v-for="(_, index) in children" :key="index" class="flex items-end gap-1">
      <InboxAudienceRule v-model="children[index]" class="min-w-0 flex-1" :fields="fields" :depth="depth + 1" />
      <Button variant="ghost" size="icon" :aria-label="t('mailAdmin.remove')" @click="remove(index)"><X /></Button>
    </div>
  </fieldset>
</template>
