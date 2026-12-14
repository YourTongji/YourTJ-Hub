import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import {
  readInboxMailId, readInboxClaim, readInboxPage, readInboxBlock, shouldOpenInboxPopup,
  type InboxMailContent, type InboxPopupCandidate, type InboxClaimResult,
  type InboxCampaignReceipt, type InboxReport, type InboxAudiencePreview,
} from '@gooseforum/client'

const envelope = (key: string) => JSON.parse(readFileSync(
  `../../../packages/api-contract/fixtures/inbox-${key}.json`, 'utf8',
))
const result = (key: string) => envelope(key).result

describe('inbox contract', () => {
  it('keeps a delivery ID exact through list, detail, popup, and subsequent requests', () => {
    const page = readInboxPage(result('mail-large'))
    const detail: InboxMailContent = result('mail-large-detail')
    const candidate: InboxPopupCandidate = result('popup-candidate')
    expect(page.items[0].deliveryId).toBe('9223372036854775806')
    expect(detail.item.deliveryId).toBe(page.items[0].deliveryId)
    expect(candidate.available && candidate.deliveryId).toBe(detail.item.deliveryId)
    expect(JSON.stringify({ deliveryId: readInboxMailId(detail.item.deliveryId) })).toBe('{"deliveryId":"9223372036854775806"}')
    expect(readInboxMailId(result('mail-page').items[0].deliveryId)).toBe(7201)
    for (const invalid of [null, 0, '0', 1.1, 9007199254740992, '01', '9223372036854775808', '1e5']) {
      expect(() => readInboxMailId(invalid)).toThrow()
    }
    expect(result('popup-empty')).toEqual({ available: false })
    expect(shouldOpenInboxPopup(result('popup-shown'))).toBe(true)
    expect(shouldOpenInboxPopup(result('popup-replay'))).toBe(false)
    expect(shouldOpenInboxPopup(result('popup-muted'))).toBe(false)
    expect(shouldOpenInboxPopup({ state: 'future', changed: true })).toBe(false)
  })

  it('keeps publisher progress separate from complete run and interaction metrics', () => {
    const audience: InboxAudiencePreview = result('audience-preview')
    const receipt: InboxCampaignReceipt = result('campaign-publish')
    const report: InboxReport = result('campaign-report')
    expect(audience.count).toBe(receipt.estimatedRecipients)
    expect(receipt.status).toBe('running')
    expect(report.runs[0].status).toBe('running')
    expect(report.runs[0].created).toBe(28)
    expect(result('publisher-progress')).not.toHaveProperty('metrics')
    expect(result('publisher-progress').runs[0]).not.toHaveProperty('cursor')
  })

  it('keeps prior grants visible without offering expired items again', () => {
    const receipt = readInboxClaim(result('claim-expired-receipt'))
    expect(receipt.claimState).toBe('partial')
    expect(receipt.claimable).toBe(false)
    expect(receipt.attachments.map(item => item.status)).toEqual(['granted', 'expired'])
  })

  it('does not guess at future states or render raw payloads', () => {
    const data = result('claim-all')
    const known: InboxClaimResult = data
    expect(readInboxClaim(known).attachments[0].status).toBe('granted')
    data.claimState = 'future'
    data.claimable = true
    data.attachments[0].status = 'future'
    const future = readInboxClaim(data)
    expect(future.claimable).toBe(true)
    expect(future.claimState).toBe('unknown')
    expect(future.attachments[0].status).toBe('unknown')
    expect(readInboxBlock({ type: 'future', payload: { html: 'private' } })).toEqual({ type: 'unsupported' })
    expect(readInboxClaim({ ...data, attachments: null }).attachments).toEqual([])
    expect(readInboxPage({ ...result('mail-large'), items: null }).items).toEqual([])
    expect(readInboxPage(result('mail-empty')).items).toEqual([])
    expect(envelope('not-found')).toMatchObject({ code: 1, messageCode: 'page.notFound', result: null })
  })
})
