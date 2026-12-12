import type { InboxCampaignMetrics, InboxMetric, InboxRecipientQuery } from '@gooseforum/client'

const measures = ['read', 'popup', 'dismiss', 'snooze', 'cta', 'claim', 'fullClaim', 'expiredUnclaimed'] as const

export function metricRows(metrics: InboxCampaignMetrics) {
  const result: { key: typeof measures[number], metric: InboxMetric }[] = []
  for (const key of measures) {
    const metric = metrics[key]
    if (metric) result.push({ key, metric })
  }
  return result
}

export function reportKey(key: string) {
  return `mailStats.${key}`
}

export function recipientQuery(id: number, by: 'userId' | 'username', input: string): InboxRecipientQuery | undefined {
  const value = input.trim()
  if (by === 'username') {
    return value && [...value].length <= 64 ? { id, username: value } : undefined
  }
  const uid = Number(value)
  return /^[1-9]\d*$/.test(value) && Number.isSafeInteger(uid) ? { id, userId: uid } : undefined
}
