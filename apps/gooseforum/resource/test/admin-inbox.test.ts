import { describe, expect, it } from 'vitest'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { AdminPermission, configureAdminAccess, canVisitAdminPath } from '../src/admin/runtime/access'
import {
  attachBadge, command, describeAudience, draftFor, fieldLabel, localTime, mailKey, maximum,
  parseValue, removeAttachment, schedule, toIso, validateDraft,
} from '../src/admin/pages/management/inbox/model'
import zh from '../src/locales/zh'
import en from '../src/locales/en'
import de from '../src/locales/de'
import ja from '../src/locales/ja'
import type { InboxCampaignRecord, InboxEditorOptions } from '@gooseforum/client'

const fixture = <T>(name: string) => JSON.parse(readFileSync(resolve(__dirname,
  '../../../../packages/api-contract/fixtures/inbox-' + name + '.json'), 'utf8')).result as T
const record = fixture<InboxCampaignRecord>('campaign-record')
const options = fixture<InboxEditorOptions>('editor-options')

describe('inbox composer', () => {
  it('denies the direct URL without the campaign permission', () => {
    configureAdminAccess([AdminPermission.UserManager])
    expect(canVisitAdminPath('/admin/inbox-mail')).toBe(false)
    for (const role of [AdminPermission.Admin, AdminPermission.PageManager, AdminPermission.SiteManager]) {
      configureAdminAccess([role])
      expect(canVisitAdminPath('/admin/inbox-mail')).toBe(true)
    }
    configureAdminAccess([])
  })
  it('starts with only the editor and restores pinned settings without mutating the original', () => {
    expect(draftFor(19).audience).toMatchObject({ kind: 'filter', payload: { where: { field: 'user_id', value: 19 } } })
    const draft = draftFor(12, record.spec)
    expect(draft.audience).toEqual(record.spec.audience)
    schedule(draft, 'event')
    expect(draft.trigger?.event).toBe('user.signup')
    expect(draft.dedupePolicy).toBe('event_occurrence_user')
    schedule(draft, 'scheduled')
    expect(draft.trigger).toBeUndefined()
    expect(validateDraft(draft)).toBe('invalidSchedule')
    draft.scheduledAt = '2099-01-01T10:20:00Z'
    expect(toIso(localTime(draft.scheduledAt))).toBe('2099-01-01T10:20:00.000Z')
    draft.expiresAt = draft.scheduledAt
    expect(validateDraft(draft)).toBe('invalidDeadline')
    expect(record.spec.scheduleType).toBe('immediate')
    expect(command(record.receipt)).toEqual({ id: 1, revision: 1, confirmHash: 'a'.repeat(64) })
  })
  it('keeps exact recipient values and renders groups in all supported locales', () => {
    const id = options.fields.find(f => f.key === 'user_id')!
    expect(parseValue(id, 'in', '12，34')).toEqual([12, 34])
    expect(parseValue(id, 'eq', '9007199254740993')).toBe('9007199254740993')
    expect(parseValue(id, 'eq', '')).toBe('')
    for (const messages of [zh, en, de, ja]) {
      const t = (key: string) => {
        const text = messages.mailAdmin[key.slice('mailAdmin.'.length) as keyof typeof zh.mailAdmin]
        expect(text, key).toBeTruthy()
        return text
      }
      for (const field of options.fields) {
        fieldLabel(field.key, t)
        field.operators.forEach(op => t(mailKey('op_' + op)))
      }
      expect(describeAudience({ kind: 'filter', payload: {
        includeBots: false, where: { all: [{ field: 'user_id', op: 'eq', value: 19 },
          { any: [{ field: 'account.frozen', op: 'eq', value: false }, { field: 'role', op: 'in', value: [1, 7] }] }] },
      } }, t)).toContain('19')
    }
  })
  it('calculates a capped maximum without rounding and removes stale reward references', () => {
    const draft = draftFor(7, record.spec)
    expect(maximum(draft)).toBe('0')
    const a = attachBadge(draft, options.badges[0])
    expect(maximum(draft)).toBeNull()
    const b = attachBadge(draft, options.badges[0])
    draft.maxRecipients = Number.MAX_SAFE_INTEGER
    expect(maximum(draft)).toBe('18014398509481982')
    draft.message.blocks.push({ type: 'reward_bundle', payload: { attachmentKeys: [a, b] } })
    removeAttachment(draft, a)
    expect(draft.message.blocks[0].payload).toEqual({ attachmentKeys: [b] })
    removeAttachment(draft, b)
    expect(draft.message.blocks).toEqual([])
  })
})
