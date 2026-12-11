<script setup lang="ts">
import { appealNotice, notificationText as describeNotification } from '@/runtime/notification-text'
import UserNickname from '@/site/components/UserNickname.vue'
import { authorURL } from '@/runtime/anonymous-identity'
import { userDisplayName } from '@/runtime/private-notes'
import { computed, nextTick, onBeforeUnmount, onMounted, reactive, ref, watch } from 'vue'
import { Award, Bell, CircleSlash, Clock, Check, CheckCheck, CheckCircle2, Info, MessageCircle, Scale, ShieldAlert, UserPlus, XCircle } from '@lucide/vue'
import { useI18n } from 'vue-i18n'
import { fetchNotifications, markAllNotificationsRead, markNotificationRead } from '@/runtime/api'
import { formatDateTime } from '@/runtime/format'
import { useUnreadStatus } from '@/runtime/unread-status'
import EmptyState from '@/site/components/EmptyState.vue'
import PageHeader from '@/site/components/PageHeader.vue'
import UnreadIndicator from '@/site/components/UnreadIndicator.vue'
import type { LayoutPayload, NotificationCategory, NotificationFilter, NotificationPayload, NotificationsPageProps } from '@gooseforum/client'

const page = defineProps<{
  layout: LayoutPayload
  props: NotificationsPageProps
}>()

interface NotificationListState {
  items: NotificationPayload[]
  nextCursor: number
  hasNext: boolean
  loading: boolean
  loaded: boolean
  firstPageError?: string
}

const pageSize = 20
const activeFilter = ref<NotificationFilter>(page.props.filter ?? 'all')
const activeCategory = ref<NotificationCategory>(page.props.category ?? 'all')
const categories: NotificationCategory[] = ['all', 'mentions', 'replies', 'likes', 'following', 'system']
let categoryGeneration = 0
let listRevision = 0
// 用户最近一次主动选择的分类；服务端 payload 只在它为空或与 payload 分类相同时接管。
let userCategory: NotificationCategory | null = null
const unreadCount = ref(page.props.unreadCount)
const markingAllRead = ref(false)
const actionError = ref('')
const loadMoreEl = ref<HTMLElement | null>(null)
const { t } = useI18n()
const unreadStatus = useUnreadStatus()
let loadObserver: IntersectionObserver | undefined

const lists = reactive<Record<NotificationFilter, NotificationListState>>({
  all: {
    items: page.props.filter === 'unread' ? [] : copyNotifications(page.props.notifications),
    nextCursor: initialNextCursor(),
    hasNext: page.props.pagination.hasNext,
    loading: false,
    loaded: page.props.filter !== 'unread',
  },
  unread: {
    items: page.props.filter === 'unread' ? copyNotifications(page.props.notifications) : [],
    nextCursor: page.props.filter === 'unread' ? initialNextCursor() : 0,
    hasNext: page.props.filter === 'unread' ? page.props.pagination.hasNext : true,
    loading: false,
    loaded: page.props.filter === 'unread',
  },
})

const hasUnread = computed(() => unreadCount.value > 0)
const activeList = computed(() => lists[activeFilter.value])
const notifications = computed(() => activeList.value.items)
const loadedCount = computed(() => activeList.value.items.length)
const emptyTitle = computed(() => activeFilter.value === 'unread' ? t('notifications.unreadEmptyTitle') : t('notifications.emptyTitle'))
const emptyDescription = computed(() => activeFilter.value === 'unread' ? t('notifications.unreadEmptyDescription') : t('notifications.emptyDescription'))

watch(
  [() => page.props.notifications, () => page.layout.viewer?.id, () => page.layout.viewer?.isAuthenticated] as const,
  ([items, owner, authenticated], [previousItems, previousOwner, previousAuthenticated]) => {
    const ownerChanged = owner !== previousOwner || authenticated !== previousAuthenticated
    const awaitingOwnerPayload = ownerChanged && items === previousItems
    if (ownerChanged) {
      userCategory = null
      markingAllRead.value = false
    }
    // An accepted same-account payload replaces the visible page state even when the
    // pinned-category branch below skips list replacement; pending reads must reload.
    if (!awaitingOwnerPayload) listRevision++
    const incomingCategory = page.props.category ?? 'all'
    const incomingFilter = page.props.filter ?? 'all'
    // 服务端 payload 只在没有更新的用户选择时接管分类：同一次 flush 内既刷新
    // props 又点击分类时，点击胜出（issue #1183 第 3 项），否则 props 刷新会
    // 把选中项改回服务端分类而列表还停在用户刚加载的数据上。
    if (userCategory === null || userCategory === incomingCategory) {
      userCategory = null
      categoryGeneration++
      activeCategory.value = incomingCategory
      activeFilter.value = incomingFilter
      for (const filter of ['all', 'unread'] as const) {
        Object.assign(lists[filter], {
          items: filter === incomingFilter && !awaitingOwnerPayload ? copyNotifications(items) : [],
          nextCursor: filter === incomingFilter && !awaitingOwnerPayload ? initialNextCursor() : 0,
          hasNext: filter === incomingFilter && !awaitingOwnerPayload ? page.props.pagination.hasNext : true,
          loaded: filter === incomingFilter && !awaitingOwnerPayload,
          loading: false,
          firstPageError: undefined,
        })
      }
      actionError.value = ''
    }
    unreadCount.value = awaitingOwnerPayload ? 0 : page.props.unreadCount
    void nextTick(observeLoadMore)
  },
)

// 分类点击直接加载，不经过 activeCategory watcher：用户意图必须一次点击即生效，
// 不能与服务端 props 刷新共用握手状态。
async function selectCategory(category: NotificationCategory) {
  if (category === activeCategory.value) return
  userCategory = category
  activeCategory.value = category
  categoryGeneration++
  for (const filter of ['all', 'unread'] as const) {
    Object.assign(lists[filter], { items: [], nextCursor: 0, hasNext: true, loading: false, loaded: false, firstPageError: undefined })
  }
  await loadNotifications(activeFilter.value, true)
}

watch(activeFilter, async (filter) => {
  actionError.value = ''
  if (!lists[filter].loaded) {
    await loadNotifications(filter, true)
  }
  await nextTick()
  observeLoadMore()
})

onMounted(() => {
  observeLoadMore()
})

onBeforeUnmount(() => {
  loadObserver?.disconnect()
})

function copyNotifications(items: NotificationPayload[]) {
  return items.map((item) => ({ ...item }))
}

function initialNextCursor() {
  if (!page.props.pagination.hasNext) return 0
  const url = page.props.pagination.nextUrl
  if (!url) {
    const last = lastNotification(page.props.notifications)
    return last?.id ?? 0
  }
  try {
    const origin = typeof window !== 'undefined' ? window.location.origin : 'http://localhost'
    return Number(new URL(url, origin).searchParams.get('cursor')) || 0
  } catch {
    const last = lastNotification(page.props.notifications)
    return last?.id ?? 0
  }
}

function lastNotification(items: NotificationPayload[]) {
  return items.length > 0 ? items[items.length - 1] : undefined
}

function observeLoadMore() {
  loadObserver?.disconnect()
  if (!loadMoreEl.value || !activeList.value.hasNext || !('IntersectionObserver' in window)) return
  loadObserver = new IntersectionObserver((entries) => {
    if (entries[0]?.isIntersecting) {
      void loadNotifications(activeFilter.value)
    }
  }, { rootMargin: '160px 0px' })
  loadObserver.observe(loadMoreEl.value)
}

async function loadNotifications(filter: NotificationFilter, reset = false) {
  const list = lists[filter]
  if (list.loading) return
  if (!reset && (!list.hasNext || list.firstPageError)) return

  const generation = categoryGeneration
  const request = unreadStatus.captureNotificationRequest()
  let retry = false
  list.loading = true
  list.firstPageError = undefined
  actionError.value = ''
  try {
    const payload = await fetchNotifications(filter, reset ? 0 : list.nextCursor, pageSize, activeCategory.value)
    if (generation !== categoryGeneration || !unreadStatus.isCurrentNotificationOwner(request)) return
    if (!unreadStatus.isCurrentNotificationRequest(request)) {
      retry = true
      return
    }
    listRevision++
    const nextItems = payload.items.map((item) => ({ ...item }))
    list.items = reset ? nextItems : mergeNotifications(list.items, nextItems)
    list.nextCursor = payload.nextCursor
    list.hasNext = payload.hasNext
    list.loaded = true
    unreadCount.value = payload.unreadCount
    // List totals are unfiltered; the server independently computes category-filtered badges.
    void unreadStatus.refresh(true).catch(() => undefined)
  } catch (error) {
    if (generation !== categoryGeneration || !unreadStatus.isCurrentNotificationOwner(request)) return
    const message = error instanceof Error ? error.message : t('api.notificationsLoadFailed')
    if (!list.loaded && !list.items.length) {
      list.firstPageError = error instanceof TypeError || !message ? t('api.notificationsLoadFailed') : message
    } else {
      actionError.value = message
    }
  } finally {
    if (generation !== categoryGeneration || !unreadStatus.isCurrentNotificationOwner(request)) return
    list.loading = false
    // A confirmed read invalidates stale rows, but must not strand the selected list in an empty state.
    if (retry) void loadNotifications(filter, reset)
    await nextTick()
    observeLoadMore()
  }
}

function mergeNotifications(current: NotificationPayload[], incoming: NotificationPayload[]) {
  const seen = new Set(current.map((item) => item.id))
  const merged = [...current]
  for (const item of incoming) {
    if (seen.has(item.id)) continue
    seen.add(item.id)
    merged.push(item)
  }
  return merged
}

function setActiveFilter(filter: NotificationFilter) {
  activeFilter.value = filter
}

// 人工审核结果（issue #975）：无触发者，标题即结论，副行说明后续。
function isReviewResult(item: NotificationPayload) {
  return item.eventType === 'review_pending' || item.eventType === 'review_approved' || item.eventType === 'review_rejected'
}

// 申诉结论与审核结果同屏，但图标、详情和去向各自独立，避免“申诉被驳回”读成“新内容被拒”。
const appealIcons = { appealSubmitted: Scale, appealApproved: CheckCircle2, appealRejected: XCircle, appealStale: CircleSlash }

function reviewDetail(item: NotificationPayload) {
  const appeal = appealNotice(item)
  if (appeal) return t(`notifications.${appeal}Detail`)
  if (item.eventType === 'review_pending') return t('notifications.reviewPendingDetail')
  return item.eventType === 'review_approved' ? t('notifications.reviewApprovedDetail') : t('notifications.reviewRejectedDetail')
}

function notificationIcon(item: NotificationPayload) {
  const appeal = appealNotice(item)
  if (appeal) return appealIcons[appeal]
  if (item.eventType === 'review_pending') return Clock
  if (item.eventType === 'review_approved') return CheckCircle2
  if (item.eventType === 'review_rejected') return ShieldAlert
  if (item.eventType === 'follow') return UserPlus
  if (item.eventType === 'badge') return Award
  if (item.eventType === 'system') return Info
  return MessageCircle
}

// Private contact labels belong only to the authenticated list, never push copy.
function notificationDescription(item: NotificationPayload) {
  const actor = item.actor
  return describeNotification(actor ? { ...item, actor: { ...actor, username: userDisplayName(actor.id, actor.username, actor.nickname) } } : item, t)
}

function notificationText(item: NotificationPayload) {
  return item.topic?.title || notificationDescription(item)
}

function notificationTitleText(item: NotificationPayload) {
  return notificationDescription(item)
}

function notificationTemplateText(item: NotificationPayload) {
  const templateKey = item.payload.templateKey
  switch (templateKey) {
    case 'notifications.templates.comment':
      return t('notifications.templates.comment')
    case 'notifications.templates.mention':
      return t('notifications.templates.mention')
    case 'notifications.templates.repost':
      return t('notifications.templates.repost')
    case 'notifications.templates.quote':
      return t('notifications.templates.quote')
    case 'notifications.templates.postReply':
      return t('notifications.templates.postReply')
    case 'notifications.templates.topicPost':
      return t('notifications.templates.topicPost')
    case 'notifications.templates.follow':
      return t('notifications.templates.follow')
    case 'notifications.templates.badge': {
      // 兼容旧数据：模板参数中的 badgeName 已随收敛移除（简化落地中候选1），
      // 历史通知可能仍带该字段，运行时继续读取；新数据统一走 metadata。
      const legacyParams = item.payload.templateParams as { badgeName?: string } | undefined
      return t('notifications.templates.badge', { badge: legacyParams?.badgeName || item.payload.metadata?.badgeName || '' })
    }
    case 'notifications.templates.wikiUpdated':
      return t('notifications.templates.wikiUpdated')
    case 'notifications.templates.reviewPending':
      return t('notifications.templates.reviewPending')
    case 'notifications.templates.reviewApproved':
      return t('notifications.templates.reviewApproved')
    case 'notifications.templates.reviewRejected':
      return t('notifications.templates.reviewRejected')
    case 'notifications.templates.appealSubmitted':
    case 'notifications.templates.appealApproved':
    case 'notifications.templates.appealRejected':
    case 'notifications.templates.appealStale':
      return t(`notifications.templates.${appealNotice(item)}`)
    default:
      return ''
  }
}

function notificationTone(item: NotificationPayload) {
  if (appealNotice(item) === 'appealStale') return 'text-base-content/55'
  if (item.eventType === 'review_approved') return item.isRead ? 'text-base-content/55' : 'text-success'
  if (item.eventType === 'review_rejected') return item.isRead ? 'text-base-content/55' : 'text-error'
  if (item.eventType === 'follow') return item.isRead ? 'text-base-content/55' : 'text-success'
  if (item.eventType === 'repost') return item.isRead ? 'text-base-content/55' : 'text-success'
  if (item.eventType === 'badge') return item.isRead ? 'text-base-content/55' : 'text-warning'
  if (item.eventType === 'system') return item.isRead ? 'text-base-content/55' : 'text-warning'
  return item.isRead ? 'text-base-content/55' : 'text-primary'
}

function notificationVerb(item: NotificationPayload) {
  const templateText = notificationTemplateText(item)
  if (templateText && item.eventType !== 'badge') return templateText
  if (item.eventType === 'follow') return t('notifications.verb.follow')
  if (item.eventType === 'badge') return ''
  if (item.eventType === 'mention') return t('notifications.templates.mention')
  if (item.eventType === 'post_reply') return t('notifications.verb.reply')
  if (item.eventType === 'comment' || item.eventType === 'topic_post') return t('notifications.verb.comment')
  return notificationTitleText(item)
}

function actorName(item: NotificationPayload) {
  if (item.eventType === 'badge') return notificationTemplateText(item) || item.title || t('notifications.actorFallback')
  return userDisplayName(item.actor.id, item.actor.username || item.payload.actorName || item.payload.metadata?.followerName || t('notifications.actorFallback'), item.actor.nickname)
}

function actorURL(item: NotificationPayload) {
  return authorURL(item.actor)
}

function targetURL(item: NotificationPayload) {
  if (item.eventType === 'review_rejected' || appealNotice(item) === 'appealSubmitted') return '/settings?tab=content'
  if (item.topic) return item.topic.url
  if (item.eventType === 'badge') return item.payload.metadata?.profileUrl || actorURL(item)
  if (item.eventType === 'follow') return actorURL(item)
  return ''
}

async function markAllRead() {
  if (!hasUnread.value || markingAllRead.value) return

  const request = unreadStatus.captureNotificationRequest()
  const generation = categoryGeneration
  const snapshotRevision = listRevision
  markingAllRead.value = true
  actionError.value = ''
  try {
    await markAllNotificationsRead()
    if (!unreadStatus.isCurrentNotificationOwner(request)) return
    unreadStatus.clearNotifications(request)
    const listChanged = generation !== categoryGeneration || snapshotRevision !== listRevision
    if (!listChanged) {
      lists.all.items = lists.all.items.map((item) => ({ ...item, isRead: true }))
      lists.unread.items = []
      lists.unread.nextCursor = 0
      lists.unread.hasNext = false
      lists.unread.loaded = true
      lists.unread.firstPageError = undefined
      unreadCount.value = 0
    }
    // Reconcile either filter after confirmation. New notifications can arrive
    // after the write commits even when no read overlaps it in this browser.
    categoryGeneration++
    for (const list of Object.values(lists)) {
      list.loaded = false
      list.loading = false
    }
    void loadNotifications(activeFilter.value, true)
  } catch (error) {
    if (!unreadStatus.isCurrentNotificationOwner(request)) return
    actionError.value = error instanceof Error ? error.message : t('notifications.markAllReadFailed')
  } finally {
    if (unreadStatus.isCurrentNotificationOwner(request)) markingAllRead.value = false
  }
}

function markItemRead(item: NotificationPayload) {
  if (item.isRead) return

  const generation = categoryGeneration
  const request = unreadStatus.captureNotificationRequest()
  const snapshotRevision = listRevision
  const unreadDecrement = Math.min(unreadCount.value, 1)
  const notificationId = item.id
  const previousAll = lists.all.items.find(notification => notification.id === notificationId)
  const previousUnread = lists.unread.items.find(notification => notification.id === notificationId)

  lists.all.items = lists.all.items.map((notification) => notification.id === notificationId ? { ...notification, isRead: true } : notification)
  lists.unread.items = lists.unread.items.filter((notification) => notification.id !== notificationId)
  unreadCount.value -= unreadDecrement
  void markNotificationRead(notificationId).then(() => {
    if (!unreadStatus.isCurrentNotificationOwner(request)) return
    unreadStatus.confirmNotificationRead(request)
    if (generation !== categoryGeneration || snapshotRevision !== listRevision) {
      // A newer list can have replaced the optimistic row while this read was pending.
      lists.all.loaded = lists.unread.loaded = false
      void loadNotifications(activeFilter.value, true)
    }
  }).catch(() => {
    if (!unreadStatus.isCurrentNotificationOwner(request)) return
    if (generation === categoryGeneration) {
      if (snapshotRevision === listRevision && unreadStatus.isCurrentNotificationRequest(request)) {
        // Undo only this operation; restoring whole arrays also undoes other pending reads.
        if (previousAll) lists.all.items = lists.all.items.map(notification => notification.id === notificationId ? previousAll : notification)
        if (previousUnread && !lists.unread.items.some(notification => notification.id === notificationId)) {
          // Match the API's descending ID order; concurrent removals make captured indexes stale.
          const nextIndex = lists.unread.items.findIndex(notification => notification.id < notificationId)
          lists.unread.items.splice(nextIndex < 0 ? lists.unread.items.length : nextIndex, 0, previousUnread)
        }
        unreadCount.value += unreadDecrement
      } else {
        // Another confirmed read or list snapshot makes the old row/count unsafe to restore.
        // Reconcile the visible rows, not just the global badge, and invalidate the inactive list.
        lists.all.loaded = lists.unread.loaded = false
        void loadNotifications(activeFilter.value, true)
      }
    }
    void unreadStatus.refresh(true).catch(() => undefined)
  })
}

function markItemReadAndNavigate(item: NotificationPayload) {
  markItemRead(item)
}
</script>

<template>
  <main class="min-w-0 pb-8">
    <PageHeader :title="t('notifications.title')" :description="unreadStatus.badgeStyle.value === 'dot' ? t('notifications.summaryWithoutCounts') : t('notifications.summary', { total: loadedCount })" compact>
      <template #badge>
        <span v-if="unreadCount > 0 && unreadStatus.badgeStyle.value === 'number'" data-unread-summary class="gf-badge gf-badge-info h-5 tabular-nums" :aria-label="t('notifications.unread', { count: unreadCount })">{{ t('notifications.unread', { count: unreadCount > 99 ? '99+' : unreadCount }) }}</span>
        <UnreadIndicator v-else :unread="unreadCount > 0" badge-style="dot" />
      </template>
      <template #meta>
        <p v-if="actionError" class="mt-1 text-xs text-error">{{ actionError }}</p>
      </template>
      <template #actions>
        <button
          type="button"
          class="gf-button gf-button-sm gf-button-secondary w-fit text-xs disabled:opacity-45"
          :disabled="!hasUnread || markingAllRead"
          @click="markAllRead"
        >
          <CheckCheck class="h-4 w-4" />
          {{ markingAllRead ? t('common.loading') : t('notifications.markAllRead') }}
        </button>
      </template>
    </PageHeader>

    <section class="gf-card overflow-hidden">
      <div class="flex flex-wrap items-center gap-1 border-b border-line bg-base-200/60 p-2">
        <button v-for="category in categories" :key="category" type="button" class="gf-tab"
          :aria-pressed="activeCategory === category"
          :class="activeCategory === category ? 'bg-base-100 text-base-content shadow-sm ring-1 ring-line' : 'text-base-content/55 hover:bg-base-100/70'"
          @click="selectCategory(category)">{{ t(`notifications.tabs.${category}`) }}</button>
        <label class="ml-auto flex items-center gap-2 px-2 text-sm">
          <input type="checkbox" :checked="activeFilter === 'unread'" @change="setActiveFilter(activeFilter === 'unread' ? 'all' : 'unread')" />
          {{ t('notifications.tabs.unread') }}
        </label>
      </div>

      <div class="hidden grid-cols-[34px_minmax(0,1fr)_116px_40px] gap-3 border-b border-line bg-base-200/60 px-3 py-2 text-[11px] font-bold uppercase text-base-content/75 md:grid">
        <div />
        <div>{{ t('notifications.table.notification') }}</div>
        <div class="text-right">{{ t('notifications.table.time') }}</div>
        <div />
      </div>

      <div v-if="notifications.length" class="divide-y divide-line">
        <article
          v-for="item in notifications"
          :key="item.id"
          class="relative grid grid-cols-[34px_minmax(0,1fr)] items-center gap-3 px-3 py-2.5 transition-[background-color] hover:bg-base-200/70 md:grid-cols-[34px_minmax(0,1fr)_116px_40px]"
          :class="{ 'bg-info/10 before:absolute before:inset-y-0 before:left-0 before:w-0.5 before:bg-primary': !item.isRead }"
        >
          <div
            class="flex h-8 w-8 shrink-0 items-center justify-center rounded-md"
            :class="item.isRead ? 'bg-base-200 text-base-content/55' : 'bg-base-100 shadow-sm ring-1 ring-line'"
          >
            <component :is="notificationIcon(item)" class="h-4 w-4" :class="notificationTone(item)" />
          </div>
          <div class="min-w-0">
            <div class="flex min-w-0 items-center gap-1.5 text-sm leading-5" :class="{ 'flex-wrap': isReviewResult(item) }">
              <a v-if="actorURL(item) && item.eventType !== 'badge'" :href="actorURL(item)" class="max-w-[42%] shrink-0 truncate font-semibold text-base-content hover:text-primary" @click="markItemReadAndNavigate(item)">
                <UserNickname :style-definition="item.actor?.decoration?.nicknameStyle">{{ actorName(item) }}</UserNickname>
              </a>
              <span v-else class="shrink-0 font-semibold text-base-content" :class="isReviewResult(item) ? 'w-full' : 'max-w-[42%] truncate'">{{ item.eventType === 'follow' ? actorName(item) : notificationTitleText(item) }}</span>
              <span class="shrink-0 text-base-content/55">{{ item.actor.id || item.actor.publicUid || item.eventType === 'follow' ? notificationVerb(item) : '' }}</span>
              <a v-if="isReviewResult(item) && targetURL(item)" :href="targetURL(item)" class="min-w-0 truncate font-medium text-primary" @click="markItemReadAndNavigate(item)">{{ item.payload.topicTitle || t('contentReview.view') }}</a>
              <span v-else-if="isReviewResult(item)" class="min-w-0 truncate font-medium text-base-content/75">{{ item.payload.topicTitle }}</span>
              <a
                v-else-if="item.topic"
                :href="item.topic.url"
                class="min-w-0 max-w-full truncate font-semibold text-primary hover:text-primary"
                @click="markItemReadAndNavigate(item)"
              >
                {{ notificationText(item) }}
              </a>
              <a
                v-else-if="item.eventType === 'badge' && targetURL(item)"
                :href="targetURL(item)"
                class="font-semibold text-warning hover:text-warning"
                @click="markItemReadAndNavigate(item)"
              >
                {{ notificationText(item) }}
              </a>
              <a
                v-else-if="item.eventType === 'follow' && actorURL(item)"
                :href="actorURL(item)"
                class="font-semibold text-success hover:text-success/90"
                @click="markItemReadAndNavigate(item)"
              >
                {{ t('notifications.viewProfile') }}
              </a>
              <span v-else-if="item.actor.id || item.actor.publicUid || item.eventType === 'follow'" class="font-medium text-base-content/75">{{ notificationText(item) }}</span>
              <span v-if="!item.isRead" class="h-1.5 w-1.5 rounded-full bg-primary" />
            </div>
            <p v-if="isReviewResult(item)" class="mt-0.5 text-xs text-base-content/55">
              {{ reviewDetail(item) }}
            </p>
            <p v-else-if="item.content && item.content !== notificationText(item)" class="mt-0.5 line-clamp-1 text-xs text-base-content/55">{{ item.content }}</p>
            <p v-if="!targetURL(item)" class="mt-0.5 text-xs text-base-content/55">{{ t('notifications.noDirectTarget') }}</p>
            <time class="mt-1 block text-xs text-base-content/55 md:hidden">{{ formatDateTime(item.createdAt) }}</time>
          </div>
          <time class="hidden text-right text-xs font-medium tabular-nums text-base-content/55 md:block">{{ formatDateTime(item.createdAt) }}</time>
          <button
            v-if="!item.isRead"
            type="button"
            class="absolute right-2 top-2 inline-flex h-7 w-7 items-center justify-center rounded-md text-icon-muted transition-colors hover:bg-base-100 hover:text-primary focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2 md:static"
            :title="t('notifications.markRead')"
            :aria-label="t('notifications.markRead')"
            @click.stop="markItemRead(item)"
          >
            <Check class="h-4 w-4" />
          </button>
        </article>
      </div>

      <EmptyState v-else-if="activeList.loading" :icon="Bell" :title="t('notifications.loadingMore')" loading />

      <EmptyState v-else-if="activeList.firstPageError" :icon="Bell" :title="activeList.firstPageError">
        <button type="button" class="gf-button gf-button-sm gf-button-secondary" @click="loadNotifications(activeFilter, true)">
          {{ t('common.retry') }}
        </button>
      </EmptyState>

      <EmptyState v-else :icon="Bell" :title="emptyTitle" :description="emptyDescription" />

      <div v-if="!activeList.firstPageError" ref="loadMoreEl" class="border-t border-line px-4 py-3 text-center text-xs font-semibold text-base-content/55">
        <button
          v-if="activeList.hasNext"
          type="button"
          class="gf-button gf-button-sm gf-button-ghost"
          :disabled="activeList.loading"
          @click="loadNotifications(activeFilter)"
        >
          {{ activeList.loading ? t('notifications.loadingMore') : t('notifications.loadMore') }}
        </button>
        <span v-else-if="notifications.length">{{ t('notifications.noMore') }}</span>
      </div>
    </section>
  </main>
</template>
