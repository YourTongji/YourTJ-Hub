import type { NotificationPayload } from '@gooseforum/client'

export type AppealNotice = 'appealSubmitted' | 'appealApproved' | 'appealRejected' | 'appealStale'

// 申诉结论复用三种审核事件类型，只用模板区分（#1114）；更早的受理回执是 reviewPending + 内容管理链接。
export function appealNotice(item: Pick<NotificationPayload, 'eventType' | 'payload'>): AppealNotice | '' {
  const match = /^notifications\.templates\.(appeal(?:Submitted|Approved|Rejected|Stale))$/.exec(item.payload.templateKey ?? '')
  if (match) return match[1] as AppealNotice
  if (item.eventType === 'review_pending' && item.payload.metadata?.profileUrl === '/settings?tab=content') return 'appealSubmitted'
  return ''
}

export function notificationBadgeName(item: Pick<NotificationPayload, 'payload'>): string {
  // Older notices stored the badge name in templateParams.
  const legacy = item.payload.templateParams as { badgeName?: string } | undefined
  return item.payload.metadata?.badgeName?.trim() || legacy?.badgeName?.trim() || ''
}

// System notification callers must pass only public presentation fields.
export function notificationText(
  item: Pick<NotificationPayload, 'eventType' | 'payload'> & Partial<NotificationPayload>,
  t: (key: string, params?: Record<string, string>) => string,
  surface: 'list' | 'push' = 'push',
): string {
  const actor = item.actor?.username || item.payload.actorName || item.payload.metadata?.followerName || t('notifications.actorFallback')
  const topic = item.topic?.title || item.payload.topicTitle || ''
  const event = surface === 'push' && item.payload.hasDirectMention ? 'mention' : item.eventType
  const key: Record<string, string> = { mention: 'mention', post_reply: 'reply', comment: 'comment', topic_post: 'topicPost', like: 'like', repost: 'repost', quote: 'quote', follow: 'follow', wiki_updated: 'wiki', badge: 'badge', review_pending: 'reviewPending', review_approved: 'reviewApproved', review_rejected: 'reviewRejected' }
  if (!key[event]) {
    const title = (item.title || item.payload.title || '').trim()
    return title && !title.startsWith('notifications.') ? title : t('notifications.fallback')
  }
  if (event.startsWith('review_')) return t(`notifications.templates.${appealNotice(item) || key[event]}`)
  if (event === 'badge') {
    const badge = notificationBadgeName(item)
    if (!badge) return t('notifications.badgeGeneric')
    return t('notifications.presentation.badge', { badge: t('notifications.presentation.badgeLabel', { badge }) })
  }
  // The list renders the topic as a separate link even when there is no actor link.
  const withTopic = surface === 'push' && topic && ['mention', 'comment', 'topic_post', 'wiki_updated'].includes(event)
  return t(`notifications.presentation.${key[event]}${withTopic ? 'Topic' : ''}`, { actor, topic })
}
