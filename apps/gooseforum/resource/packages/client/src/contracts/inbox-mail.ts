import type { components } from '../gen/openapi.js'

export type InboxMessageInput = components['schemas']['InboxMessageInput']
export type InboxMessageView = components['schemas']['InboxMessageView']
export type InboxBlock = InboxMessageView['blocks'][number]

const reference = /^[A-Za-z0-9_.:-]{1,64}$/

function isSitePath(url: string): boolean {
  if (!url.startsWith('/') || url.startsWith('//') || /[\\<>\u0000-\u001f\u007f]/.test(url)) return false
  try {
    const path = decodeURIComponent(url.split(/[?#]/, 1)[0])
    return !path.startsWith('//') && !path.includes('\\')
  } catch {
    return false
  }
}

// Older clients only render fields they understand. Never render a raw
// payload, including in the fallback for a newer block type.
export function readInboxBlock(value: unknown): InboxBlock {
  const fallback = { type: 'unsupported' } as const
  if (!value || typeof value !== 'object' || !('type' in value) || !('payload' in value)) return fallback
  const { type, payload } = value
  if (!payload || typeof payload !== 'object') return fallback
  if (type === 'badge_card' && 'badgeCode' in payload) {
    const { badgeCode } = payload
    if (typeof badgeCode === 'string' && reference.test(badgeCode)) return { type, payload: { badgeCode } }
  }
  if (type === 'reward_bundle' && 'attachmentKeys' in payload) {
    const keys = payload.attachmentKeys
    if (Array.isArray(keys) && keys.length > 0 && keys.length <= 64 && new Set(keys).size === keys.length &&
        keys.every(key => typeof key === 'string' && reference.test(key))) {
      return { type, payload: { attachmentKeys: keys } }
    }
  }
  if (type === 'action_card' && 'label' in payload && 'url' in payload) {
    const { label, url } = payload
    if (typeof label === 'string' && label.trim() && typeof url === 'string' && isSitePath(url)) {
      return { type, payload: { label, url } }
    }
  }
  return fallback
}

export type InboxAudienceSpec = components['schemas']['InboxAudienceSpec']
export type InboxAudienceNode = components['schemas']['InboxAudienceNode']
export type InboxAudiencePreview = components['schemas']['InboxAudiencePreview']

export type InboxAttachmentInput = components['schemas']['InboxAttachmentInput']
export type InboxPresentation = components['schemas']['InboxPresentation']
export type InboxCampaignSpec = components['schemas']['InboxCampaignSpec']
export type InboxCampaignCreate = components['schemas']['InboxCampaignCreate']
export type InboxCampaignUpdate = components['schemas']['InboxCampaignUpdate']
export type InboxCampaignAction = components['schemas']['InboxCampaignAction']
export type InboxCampaignReceipt = components['schemas']['InboxCampaignReceipt']

export type InboxTriggerSpec = components['schemas']['InboxTriggerSpec']

export type InboxMailQuery = components['schemas']['InboxMailQuery']
export type InboxDeliveryRequest = components['schemas']['InboxDeliveryRequest']
export type InboxMailItem = components['schemas']['InboxMailItem']
export type InboxMailPage = components['schemas']['InboxMailPage']
export type InboxMailContent = components['schemas']['InboxMailContent']
export type InboxMailChange = components['schemas']['InboxMailChange']

export type InboxAttachmentView = components['schemas']['InboxAttachmentView']

export type InboxClaimResult = components['schemas']['InboxClaimResult']

export type InboxCampaignSummary = components['schemas']['InboxCampaignSummary']
export type InboxCampaignPage = components['schemas']['InboxCampaignPage']
export type InboxCampaignRecord = components['schemas']['InboxCampaignRecord']
export type InboxEditorOptions = components['schemas']['InboxEditorOptions']
export type InboxTestReceipt = components['schemas']['InboxTestReceipt']

export type InboxReport = components['schemas']['InboxReport']
export type InboxCampaignMetrics = components['schemas']['InboxCampaignMetrics']
export type InboxRunProgress = components['schemas']['InboxRunProgress']
export type InboxRecipientQuery = components['schemas']['InboxRecipientQuery']
export type InboxRecipientReport = components['schemas']['InboxRecipientReport']
export type InboxDeliveryFact = components['schemas']['InboxDeliveryFact']
export type InboxClaimFact = components['schemas']['InboxClaimFact']
export type InboxMetric = components['schemas']['InboxMetric']

/** Prepare is rate limited. A resume confirmation continues the original run and can still expire before execution. */
export type InboxPrepare = components['schemas']['InboxPrepare']
export type InboxConfirmation = components['schemas']['InboxConfirmation']
export type InboxDecision = components['schemas']['InboxDecision']

export type InboxPublisherReport = components['schemas']['InboxPublisherReport']
export type InboxMailId = components['schemas']['InboxMailId']
export type InboxMailCursor = components['schemas']['InboxMailCursor']
export type InboxClaimState = components['schemas']['InboxClaimState']
export type InboxCampaignStatus = components['schemas']['InboxCampaignStatus']
export type InboxPopupState = components['schemas']['InboxPopupState']
export type InboxPopupAction = components['schemas']['InboxPopupAction']
export type InboxPopupCandidate = components['schemas']['InboxPopupCandidate']
export type InboxPopupQuery = components['schemas']['InboxPopupQuery']
export type InboxPopupDecision = components['schemas']['InboxPopupDecision']

// IDs stay opaque on the wire. Never coerce a large decimal string to Number.
export function readInboxMailId(value: unknown, cursor = false): InboxMailId {
  if (typeof value === 'number' && Number.isSafeInteger(value) && value >= (cursor ? 0 : 1)) return value
  if (cursor && value === '0') return value
  if (typeof value === 'string' && /^[1-9][0-9]{0,18}$/.test(value) &&
      (value.length < 19 || value <= '9223372036854775807')) return value
  throw new TypeError('Invalid inbox ID')
}

const claimStates = {
  none: true, unclaimed: true, partial: true, claimed: true, expired: true,
} satisfies Record<InboxClaimState, true>
const attachmentStates = {
  unclaimed: true, pending: true, granted: true, already_owned: true,
  failed: true, expired: true, dry_run: true,
} satisfies Record<InboxAttachmentView['status'], true>

function known<T extends string>(states: Record<T, true>, state: T): T | 'unknown' {
  return Object.prototype.hasOwnProperty.call(states, state) ? state : 'unknown'
}

export function readInboxPage(page: InboxMailPage) {
  return {
    nextCursor: readInboxMailId(page.nextCursor, true),
    items: (page.items ?? []).map(item => ({
      ...item, deliveryId: readInboxMailId(item.deliveryId),
      claimState: known(claimStates, item.claimState),
    })),
  }
}

/** A replay after expiry can report earlier grants. Only claimable authorizes offering a retry. */
export function readInboxClaim(result: InboxClaimResult) {
  return {
    ...result, deliveryId: readInboxMailId(result.deliveryId),
    claimState: known(claimStates, result.claimState),
    attachments: (result.attachments ?? []).map(item => ({
      ...item, id: readInboxMailId(item.id),
      status: known(attachmentStates, item.status),
    })),
  }
}

export function shouldOpenInboxPopup(decision: { state: string, changed: boolean }): boolean {
  return decision.changed === true && decision.state === 'shown'
}
