import { notificationText } from './notification-text'
import { i18n } from './i18n'
import { navigateAppTo } from './app-navigation'
import { fetchNotifications } from './api'
import type { NotificationPayload } from '@gooseforum/client'

/**
 * 浏览器级通知（Web Notification API，issue #444）。
 *
 * 纯前端通道：复用 unread-status 的 30s 轮询结果，按最新未读通知 id（latestUnreadId）推进触发：
 * 页面处于后台时出现比已通知 id 更新的未读才弹系统通知，未读持续期间新通知不漏报；
 * 无来源 id 或服务端无法确认投递资格时，只保留站内提示。需要用户显式开启
 * （设置页 privacy 开关）并授予权限；权限被拒时优雅降级为铃铛红点 + 文档标题，不影响现有行为。
 */

const STORAGE_KEY = 'goose:browser-notifications'
const DEDUP_CHANNEL_NAME = 'goose:browser-notifications-dedup'
const DEDUP_STORAGE_KEY = 'goose:notification-shown-at'
// Bounded source ledger (localStorage + Cache API): the newest 256 source IDs
// cover the polling replay window. A longer window needs an expiry store.
const SOURCE_STORAGE_KEY = 'goose:notification-sources'
// 去重窗口取轮询间隔（30s）的两倍：各标签页轮询相位不同，最坏情况两个 tab 的翻转检测相差近一个周期。
const DEDUP_WINDOW_MS = 60_000
const NOTIFICATION_ICON = '/static/pic/icon_300.webp'
const NOTIFICATION_TAG = 'goose:unread'

const shownSources = new Set<string>()
let lastShownAt = 0
let channel: BroadcastChannel | null | undefined
// 已通知过的最新未读通知 id：仅本标签页内存，不落 localStorage
// （跨标签页/SW 由来源 ID 账本负责；无 ID 的旧响应保留时间窗）。
let lastNotifiedUnreadId = 0
let unreadGeneration = 0
let retryPending = false

// Clearing unread state and leaving an account both invalidate pending lookups,
// including those waiting for a cross-tab lock or the Cache API.
export function resetBrowserNotificationCursor() {
  unreadGeneration++
  lastNotifiedUnreadId = 0
  retryPending = false
}

// 模块加载即打开去重频道（不等首次弹出）：Web Push（sw.js）在弹出通知后会
// 向同一频道广播 {source, at}。若只在 markShown 时才懒建频道，首个轮询翻转发生在
// SW 广播之后（本页尚未监听）就会漏掉抑制信号，造成同一事件双弹。
ensureDedupChannel()

export function isBrowserNotificationSupported(): boolean {
  return typeof window !== 'undefined' && 'Notification' in window
}

export function isBrowserNotificationEnabled(): boolean {
  if (!isBrowserNotificationSupported()) return false
  try {
    return window.localStorage.getItem(STORAGE_KEY) === 'on'
  } catch {
    return false
  }
}

function writePreference(enabled: boolean) {
  try {
    if (enabled) window.localStorage.setItem(STORAGE_KEY, 'on')
    else window.localStorage.removeItem(STORAGE_KEY)
  } catch {
    // 偏好读写失败只影响系统通知，不应破坏设置页其他功能。
  }
}

export function requestBrowserNotificationPermission(): Promise<NotificationPermission> {
  if (!isBrowserNotificationSupported()) return Promise.resolve('denied')
  if (window.Notification.permission !== 'default') return Promise.resolve(window.Notification.permission)
  return window.Notification.requestPermission()
}

/** 开启浏览器通知：请求权限并在授予后写入偏好；未授予时不落偏好，返回 false。 */
export async function enableBrowserNotifications(): Promise<boolean> {
  const permission = await requestBrowserNotificationPermission()
  if (permission !== 'granted') return false
  writePreference(true)
  return true
}

export function disableBrowserNotifications() {
  writePreference(false)
}

function readShownAt(): number {
  try {
    return Number(window.localStorage.getItem(DEDUP_STORAGE_KEY)) || 0
  } catch {
    return 0
  }
}

function ensureDedupChannel() {
  if (channel !== undefined) return
  // BroadcastChannel 尚不可用（老浏览器/模块加载早于 channel 注入的测试环境）
  // 时保持 undefined 直接返回：后续环境可用时 markShown 会重试重建，避免
  // 永久锁死为 null 导致跨标签页/SW 的抑制信号全部丢失。
  if (typeof BroadcastChannel === 'undefined') return
  try {
    const bc = new BroadcastChannel(DEDUP_CHANNEL_NAME)
    bc.onmessage = (event: MessageEvent<{ at?: number; source?: string }>) => {
      if (event.data?.source) {
        shownSources.add(event.data.source)
        if (shownSources.size > 256) shownSources.delete(shownSources.values().next().value!)
      }
      const at = event.data?.at
      if (typeof at === 'number' && at > lastShownAt) lastShownAt = at
    }
    channel = bc
  } catch {
    // 构造失败（如隐私模式限制）：本会话内不再重试。
    channel = null
  }
}

function markShown(source = '') {
  if (source) {
    shownSources.add(source)
    if (shownSources.size > 256) shownSources.delete(shownSources.values().next().value!)
    try {
      const sources = JSON.parse(window.localStorage.getItem(SOURCE_STORAGE_KEY) || '[]') as string[]
      window.localStorage.setItem(SOURCE_STORAGE_KEY, JSON.stringify([...sources.filter(key => key !== source), source].slice(-256)))
    } catch {}
  }
  lastShownAt = Date.now()
  try {
    window.localStorage.setItem(DEDUP_STORAGE_KEY, String(lastShownAt))
  } catch {
    // 存储不可用时至少保留本标签页内（内存）去重。
  }
  ensureDedupChannel()
  channel?.postMessage({ at: lastShownAt, source })
}

/**
 * 展示浏览器通知。全部条件满足才弹：
 * 浏览器支持、偏好开启、权限已授予、页面处于后台、去重窗口内未被其他标签页弹过。
 * mention 带有已查询的楼层目标时直达楼层；缺字段/失败回退通知中心。
 */
function canShowBrowserNotification(source = ''): boolean {
  if (!isBrowserNotificationSupported()) return false
  if (!isBrowserNotificationEnabled()) return false
  if (window.Notification.permission !== 'granted') return false
  if (!document.hidden) return false
  if (source) {
    if (shownSources.has(source)) return false
    try { if ((JSON.parse(window.localStorage.getItem(SOURCE_STORAGE_KEY) || '[]') as string[]).includes(source)) return false } catch {}
    return true
  }
  const shownAt = Math.max(lastShownAt, readShownAt())
  if (Date.now() - shownAt < DEDUP_WINDOW_MS) return false

  return true
}

function mentionTarget(item?: NotificationPayload): string {
  const positive = (value: unknown): value is number => typeof value === 'number' && Number.isSafeInteger(value) && value > 0
  const topicId = item?.payload?.topicId ?? item?.topic?.id
  if (!positive(topicId)) return '/notifications'
  const base = `/p/post/${topicId}`
  const postNo = item?.payload?.postNo
  if (positive(postNo)) return `${base}/${postNo}`
  const postId = item?.payload?.postId
  return positive(postId) ? `${base}#post-${postId}` : base
}

export function showBrowserNotification(type: string, item?: NotificationPayload, sourceId = item?.id ?? 0): boolean {
  const source = sourceId > 0 ? `notification:${sourceId}` : ''
  if (!canShowBrowserNotification(source)) return false
  const event = item?.eventType ?? type
  const target = event === 'review_pending' || event === 'review_rejected'
    ? '/settings?tab=content'
    : item?.topic?.url || (event === 'mention' ? mentionTarget(item) : '/notifications')
  const notification = new window.Notification(i18n.global.t('notifications.title'), {
    body: notificationText(item ?? { eventType: type, payload: { actorId: 0 } }, i18n.global.t),
    icon: NOTIFICATION_ICON,
    tag: source ? `goose-push-${source}` : NOTIFICATION_TAG,
  })
  notification.onclick = () => {
    notification.close()
    window.focus()
    if (!navigateAppTo(target)) {
      // 导航桥未注册（极端时序）：回退整页跳转，保证点击必然可达通知中心
      window.location.href = target
    }
  }
  markShown(source)
  return true
}

async function showSourceNotification(id: number, type: string, isRetry: boolean) {
  const generation = unreadGeneration
  const source = `notification:${id}`
  if (!canShowBrowserNotification(source)) return
  let item: NotificationPayload | undefined
  try {
    // The server rechecks the exact unread source against the shared push policy.
    const result = await fetchNotifications('delivery', id + 1, 1)
    item = result.items.find(candidate => candidate.id === id)
  } catch {
    // Only a failed lookup can retry. A denied source returns an empty list.
    if (!isRetry && generation === unreadGeneration && id === lastNotifiedUnreadId) retryPending = true
    return
  }
  if (generation !== unreadGeneration || item?.isRead !== false || item.contentUnavailable) return
  const show = async () => {
    if (generation !== unreadGeneration) return
    let cache: Cache | undefined
    const key = new URL(`/__notification-source/${source}`, window.location.href).href
    try {
      if (typeof caches !== 'undefined') {
        cache = await caches.open('goose-notification-sources-v1')
        if (await cache.match(key)) return
      }
    } catch { cache = undefined }
    if (generation !== unreadGeneration || !showBrowserNotification(type, item, id) || !cache) return
    try {
      await cache.put(key, new Response('1'))
      const keys = await cache.keys()
      for (const old of keys.slice(0, Math.max(0, keys.length - 256))) await cache.delete(old)
    } catch {} // Storage restrictions leave the source broadcast and tab ledger as fallback.
  }
  if (typeof navigator !== 'undefined' && navigator.locks) {
    try { await navigator.locks.request(`goose-notification:${source}`, show) }
    catch { await show() }
  } else await show()
}

/**
 * 轮询触发入口：按最新未读通知 id 推进，未读持续期间新通知（更大 id）不漏报。
 * 语义：页面可见时用户在看红点/页面本身，只推进游标不弹（避免「已见还补弹」）；
 * 切后台后新 id 才会触发；每轮只弹最新 id，按来源 ID 去重。
 */
export function maybeNotifyUnread(_previous: boolean, current: boolean, type: string, latestUnreadId = 0) {
  if (!current) {
    resetBrowserNotificationCursor()
    return
  }
  const id = latestUnreadId > 0 ? latestUnreadId : 0
  if (!Number.isSafeInteger(id + 1) || id <= 0) return
  if (!document.hidden) {
    unreadGeneration++
    retryPending = false
    lastNotifiedUnreadId = Math.max(lastNotifiedUnreadId, id)
    return
  }
  const isRetry = retryPending && id === lastNotifiedUnreadId
  if (id <= lastNotifiedUnreadId && !isRetry) return
  // 先占用本次机会，避免请求未结束时重复轮询同一条通知。
  lastNotifiedUnreadId = id
  retryPending = false
  return showSourceNotification(id, type, isRetry)
}
