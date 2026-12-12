import type {
  InboxAudienceNode, InboxAudienceSpec, InboxCampaignReceipt, InboxCampaignSpec,
  InboxEditorOptions, InboxMessageInput, InboxPresentation,
} from '@gooseforum/client'

export type MailDraft = InboxCampaignSpec & {
  message: Required<InboxMessageInput>
  attachments: NonNullable<InboxCampaignSpec['attachments']>
  presentation: InboxPresentation
}
export type AudienceField = InboxEditorOptions['fields'][number]
export type Condition = Extract<InboxAudienceNode, { field: string }>
export type Text = (key: string) => string
export const steps = ['content', 'audience', 'schedule', 'presentation', 'rewards', 'preview', 'review'] as const

export function ownAudience(id: number): InboxAudienceSpec {
  return { kind: 'filter', payload: { includeBots: false, where: { field: 'user_id', op: 'eq', value: id } } }
}

export function draftFor(id: number, spec?: InboxCampaignSpec): MailDraft {
  // The safe starting audience is the editor. Switching to everyone is explicit.
  const copy: InboxCampaignSpec = spec ? JSON.parse(JSON.stringify(spec)) : {
    name: '', message: { title: '', schemaVersion: 1 }, priority: 0, maxRecipients: 0,
    audience: ownAudience(id), scheduleType: 'immediate',
  }
  return {
    ...copy,
    message: { summary: '', bodyMarkdown: '', blocks: [], ...copy.message },
    presentation: copy.presentation?.popupEnabled
      ? { ...copy.presentation, dailyLimit: copy.presentation.dailyLimit || 2,
        maxImpressions: copy.presentation.maxImpressions || 3, popupDelaySeconds: copy.presentation.popupDelaySeconds || 0,
        snoozeDays: copy.presentation.snoozeDays || 1 }
      : { popupEnabled: false },
    attachments: copy.attachments ?? [],
  }
}

export function schedule(draft: MailDraft, mode: InboxCampaignSpec['scheduleType']) {
  draft.scheduleType = mode
  if (mode !== 'scheduled') delete draft.scheduledAt
  if (mode === 'event') draft.trigger = { event: 'user.signup', schemaVersion: 1 }
  else delete draft.trigger
  draft.dedupePolicy = mode === 'event' ? 'event_occurrence_user' : 'campaign_version_user'
}

export function command(receipt: InboxCampaignReceipt) {
  return { id: receipt.id, revision: receipt.revision, confirmHash: receipt.configHash }
}

export function localTime(iso?: string) {
  if (!iso) return ''
  const d = new Date(iso)
  if (!Number.isFinite(d.getTime())) return ''
  return new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 16)
}

export function toIso(local: string) {
  return local && Number.isFinite(Date.parse(local)) ? new Date(local).toISOString() : undefined
}

export function mailKey(value: string) {
  return 'mailAdmin.' + value.replace(/[._]([a-z])/g, (_, initial: string) => initial.toUpperCase())
}

export function fieldLabel(key: string, t: Text) {
  return t(mailKey('field_' + key))
}

export function describeAudience(spec: InboxAudienceSpec, t: Text): string {
  function describe(node: InboxAudienceNode): string {
    if ('field' in node) {
      const value = Array.isArray(node.value) ? node.value.join(', ')
        : typeof node.value === 'boolean' ? t(mailKey(node.value ? 'yes' : 'no'))
        : node.field === 'account.actor_type' ? t(mailKey(String(node.value))) : node.value
      return `${fieldLabel(node.field, t)} ${t(mailKey('op_' + node.op))} ${value}`
    }
    const join = 'all' in node ? 'and' : 'or'
    return '(' + ('all' in node ? node.all : node.any).map(describe).join(` ${t(mailKey(join))} `) + ')'
  }
  if (spec.kind === 'all') return t('mailAdmin.everyone')
  return describe(spec.payload.where) + (spec.payload.includeBots ? ' · ' + t('mailAdmin.includeBots') : '')
}

export function parseValue(field: AudienceField, op: string, raw: string): Condition['value'] {
  if (field.type === 'bool') return raw === 'true'
  if (field.type === 'time' && op !== 'within_days') return toIso(raw) ?? ''
  const number = ['id', 'role', 'integer', 'count'].includes(field.type) || op === 'within_days'
  const scalar = (x: string) => {
    const v = x.trim()
    if (!number) return v
    const n = Number(v)
    // Never silently round a recipient ID or turn a blank into zero.
    return /^-?\d+$/.test(v) && Number.isSafeInteger(n) ? n : v
  }
  return op === 'in' ? raw.split(/[,，]/).map(scalar) : scalar(raw)
}

export function maximum(draft: MailDraft): string | null {
  if (!draft.attachments.length) return '0'
  return draft.maxRecipients > 0 && Number.isSafeInteger(draft.maxRecipients)
    ? (BigInt(draft.maxRecipients) * BigInt(draft.attachments.length)).toString()
    : null
}

export function attachBadge(draft: MailDraft, choice: InboxEditorOptions['badges'][number]) {
  const used = new Set(draft.attachments.map(row => row.key))
  let i = 1
  while (used.has('gift-' + i)) i++
  const key = 'gift-' + i
  draft.attachments.push({ key, handler: 'badge', name: choice.name, payload: { badgeCode: choice.code } })
  return key
}

export function removeAttachment(draft: MailDraft, key: string) {
  draft.attachments = draft.attachments.filter(a => a.key !== key)
  draft.message.blocks = draft.message.blocks.filter(block => {
    if (block.type !== 'reward_bundle') return true
    block.payload.attachmentKeys = block.payload.attachmentKeys.filter(v => v !== key)
    return block.payload.attachmentKeys.length > 0
  })
}

export function validateDraft(draft: MailDraft, now = Date.now()) {
  if (!draft.name.trim() || !draft.message.title.trim()) return 'needTitle'
  if (!Number.isSafeInteger(draft.maxRecipients) || draft.maxRecipients < 0) return 'invalidCap'
  if (draft.scheduleType === 'scheduled' && (!draft.scheduledAt || Date.parse(draft.scheduledAt) <= now)) return 'invalidSchedule'
  const start = Math.max(now, Date.parse(draft.scheduledAt ?? '') || 0, Date.parse(draft.startsAt ?? '') || 0)
  if ([draft.endsAt, draft.expiresAt, ...draft.attachments.map(a => a.expiresAt)].some(at => at && Date.parse(at) <= start)) return 'invalidDeadline'
  if (draft.message.blocks.some(b => b.type === 'action_card' && (!b.payload.label.trim() || !/^\/(?!\/)/.test(b.payload.url)))) return 'invalidAction'
  return ''
}
