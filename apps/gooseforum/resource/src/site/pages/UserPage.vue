<script setup lang="ts">
import { levelLabel } from '@/runtime/reward-labels'
import AgentProfileEditor from '@/site/components/AgentProfileEditor.vue'
import { useRouter } from 'vue-router'
import UserNickname from '@/site/components/UserNickname.vue'
import ProfileHeader from '@/site/components/ProfileHeader.vue'
import ProfileManageButton from '@/site/components/ProfileManageButton.vue'
import ProfileTabs from '@/site/components/ProfileTabs.vue'
import ProfileStats from '@/site/components/ProfileStats.vue'
import ProfileSectionPrivacy from '@/site/components/ProfileSectionPrivacy.vue'
import PrivateNoteEditor from '@/site/components/PrivateNoteEditor.vue'
import { userDisplayName } from '@/runtime/private-notes'
import { computed, nextTick, onActivated, onBeforeUnmount, onDeactivated, onMounted, ref, shallowReactive, watch } from 'vue'
import {
  ArrowLeft,
  Bird,
  Bookmark,
  CalendarDays,
  FileText,
  Heart,
  List,
  Lock,
  MessageCircle,
  MessageSquare,
  Feather,
  PenLine,
  Radio,
  Repeat2,
  UserRound,
  UserRoundCheck,
  UserPlus,
} from '@lucide/vue'
import { followUser } from '@/runtime/api'
// 与 UserCard 共享关注状态事实源：本页关注/取关要广播出去，卡片上的变更也要同步回来（issue #593）
import { broadcastFollowChange, onFollowChange } from '@/runtime/follow-state'
import { formatDate, formatDateTime, formatNumber, timeAgo } from '@/runtime/format'
import { fetchPage } from '@/runtime/router'
import { useContentUpdates } from '@/runtime/content-updates'
import { topicDescription, topicDisplayLabel } from '@/runtime/topic-description'
import EmptyState from '@/site/components/EmptyState.vue'
import TopicCardActions from '@/site/components/TopicCardActions.vue'
import TopicFeedPreview from '@/site/components/TopicFeedPreview.vue'
import TopicList from '@/site/components/TopicList.vue'
import TopicListFooter from '@/site/components/TopicListFooter.vue'
import UserAvatar from '@/site/components/UserAvatar.vue'
import { useResolvedStickers } from '@/site/composables/useResolvedStickers'
import { badgeClass, badgeIconURL } from '@/site/utils/badge-style'
import { socialIcons, socialLabels } from '@/site/utils/social-icons'
import { createTopicCardInteraction, type TopicCardInteraction } from '@/site/utils/topic-card-interactions'
import type { LayoutPayload, PagePayload, ProfileSectionVisibility, TopicPayload, UserActivityPayload, UserBookmarkPayload, UserConnectionPayload, UserLikePayload, UserProfileProps, UserRepostPayload } from '@gooseforum/client'
import { useI18n } from 'vue-i18n'

const page = defineProps<{
  layout: LayoutPayload
  props: UserProfileProps
}>()

const { t } = useI18n()
const router = useRouter()
const isFollowing = ref(page.props.user.isFollowing)
const isMutualFollowing = ref(page.props.user.isMutualFollowing)
const followLoading = ref(false)
const connectionLoading = ref<number | null>(null)
const followError = ref('')
const coverUrl = ref(page.props.user.profileCoverUrl || '')
const activityTopics = ref<TopicPayload[]>([])
const reposts = ref<UserRepostPayload[]>([])
const activities = ref<UserActivityPayload[]>([])
const likes = ref<UserLikePayload[]>([])
const bookmarks = ref<UserBookmarkPayload[]>([])
const connections = ref<UserConnectionPayload[]>([])
const { resolvedUrls: repostStickerUrls, ensureContentStickers: ensureRepostStickers } = useResolvedStickers()
const repostInteractions = shallowReactive(new Map<number, TopicCardInteraction>())
function clearRepostInteractions() {
  for (const interaction of repostInteractions.values()) interaction.dispose()
  repostInteractions.clear()
}
watch(() => page.layout.viewer?.id ?? 0, clearRepostInteractions, { flush: 'sync' })
watch(
  () => reposts.value.map(item => [item.topic, item.topic.liked, item.topic.bookmarked, item.topic.likeCount, item.topic.reposted, item.topic.repostCount]),
  () => {
    const ids = new Set(reposts.value.map(item => item.topic.id))
    for (const [id, interaction] of repostInteractions) {
      if (!ids.has(id)) {
        interaction.dispose()
        repostInteractions.delete(id)
      }
    }
    for (const item of reposts.value) {
      const existing = repostInteractions.get(item.topic.id)
      if (existing) existing.sync(item.topic)
      else repostInteractions.set(item.topic.id, createTopicCardInteraction(item.topic, t))
    }
    if (reposts.value.length) {
      void ensureRepostStickers(reposts.value.flatMap(item => [item.topic.description ?? '', item.topic.quotedTopic?.description ?? '']))
    }
  },
  { immediate: true },
)
watch(() => page.layout.viewer?.id ?? 0, () => {
  for (const item of reposts.value) {
    if (!repostInteractions.has(item.topic.id)) {
      repostInteractions.set(item.topic.id, createTopicCardInteraction(item.topic, t))
    }
  }
})
const pagination = ref(page.props.pagination)
const loadingMore = ref(false)
const loadError = ref('')
const loadMoreSentinel = ref<HTMLElement | null>(null)
let observer: IntersectionObserver | undefined
let contentGeneration = 0
let loadedContentPages = 1
const refreshingContent = ref(false)
// Server props re-read after a follow change (issue #1124); null until then.
const refreshedProps = ref<UserProfileProps | null>(null)
const view = computed(() => refreshedProps.value ?? page.props)

const displayName = computed(() => userDisplayName(page.props.user.userId, page.props.user.username, page.props.user.nickname))
// 简介行只承载 bio：签名永远以独立签名块呈现，不做 fallback 展示
const bioText = computed(() => page.props.user.bio || t('user.emptyBio'))
const hasBio = computed(() => Boolean(page.props.user.bio?.trim()))
const hasSignature = computed(() => Boolean(page.props.user.signature?.trim()))
const showStandaloneSignature = computed(() => hasSignature.value)
const bioIsEmpty = computed(() => !hasBio.value)
const visibleTopics = computed(() => view.value.topics)
const visibleBadges = computed(() => page.props.user.displayBadges ?? page.props.badges.slice(0, 5))
const isStandaloneConnections = computed(() => page.props.section === 'following' || page.props.section === 'followers')
const activeConnections = computed(() => isStandaloneConnections.value ? connections.value : page.props.activityTab === 'following' ? view.value.following : view.value.followers)
const isWaterfallTab = computed(() => isStandaloneConnections.value || page.props.section === 'bookmarks' || (page.props.section === 'activity' && (page.props.activityTab === 'timeline' || page.props.activityTab === 'topics' || page.props.activityTab === 'reposts' || page.props.activityTab === 'likes' || page.props.activityTab === 'bookmarks')))
const connectionTabItems = computed(() => [
  { key: 'following', label: t('user.tabs.following'), url: `/u/${page.props.user.userId}/following` },
  { key: 'followers', label: t('user.tabs.followers'), url: `/u/${page.props.user.userId}/followers` },
])
// Server-resolved visibility (issue #1124); a hidden section never renders a
// list, empty state or pagination, even if stale client state holds rows.
const visibility = computed(() => view.value.visibility)
const isVisible = (state?: ProfileSectionVisibility) => state?.visible !== false
const connectionVisibility = computed(() => {
  const key = isStandaloneConnections.value ? page.props.section : page.props.activityTab
  return key === 'followers' ? visibility.value?.followersList : visibility.value?.followingList
})
const activityVisibility = computed(() => {
  switch (page.props.activityTab) {
    case 'topics':
    case 'reposts': return visibility.value?.profileTopics
    case 'likes': return visibility.value?.profileLikes
    case 'following':
    case 'followers': return connectionVisibility.value
    case 'timeline': return visibility.value?.profileActivity
    default: return undefined
  }
})
const tabSections: Record<string, keyof NonNullable<UserProfileProps['visibility']>> = {
  timeline: 'profileActivity',
  topics: 'profileTopics',
  reposts: 'profileTopics',
  likes: 'profileLikes',
  following: 'followingList',
  followers: 'followersList',
}
// Mark locked tabs before they are opened: visitors see which sections are
// not public to them, the owner sees which ones have a narrower audience.
function tabLock(key: string): '' | 'hidden' | 'restricted' {
  // Bookmarks are never shown to anyone else, whatever the settings say.
  if (key === 'bookmarks') return page.props.isOwnProfile ? 'restricted' : ''
  const section = tabSections[key]
  const state = section ? visibility.value?.[section] : undefined
  if (!state) return ''
  if (!state.visible) return 'hidden'
  return page.props.isOwnProfile && state.audience && state.audience !== 'everyone' ? 'restricted' : ''
}
const privacyProps = computed(() => ({
  isOwnProfile: page.props.isOwnProfile,
  authenticated: Boolean(page.layout.viewer?.isAuthenticated),
  name: displayName.value,
  settingsUrl: page.props.settingsUrl,
}))
const hasActivityTopics = computed(() => activityTopics.value.length > 0)
const hasReposts = computed(() => reposts.value.length > 0)
const hasActivities = computed(() => activities.value.length > 0)
const hasLikes = computed(() => likes.value.length > 0)
const hasBookmarks = computed(() => bookmarks.value.length > 0)
const socialKeys = ['github', 'twitter', 'linkedIn', 'weibo', 'bilibili', 'zhihu'] as const
const tabItems = computed(() => [
  ...page.props.tabs.map(tab => ({
    ...tab,
    label: userTabLabel(tab.key),
    lock: tabLock(tab.key) ? t(tabLock(tab.key) === 'hidden' ? 'user.privacy.tabHidden' : 'user.privacy.tabRestricted') : '',
  })),
])
const activityTabItems = computed(() => [
  ...page.props.activityTabs.map(tab => ({ ...tab, label: userActivityTabLabel(tab.key) })),
])
const profileStats = computed(() => [
  page.props.user.level == null
    ? { label: t('user.stats.reputation'), value: page.props.user.prestige, featured: true }
    : { label: t(levelLabel(page.props.user.level)), value: page.props.user.level, featured: true },
  { label: t('user.stats.topics'), value: page.props.user.topicCount },
  { label: t('user.stats.replies'), value: page.props.user.replyCount },
  { label: t('user.stats.likesReceived'), value: page.props.user.likeReceivedCount },
  { label: t('user.stats.likesGiven'), value: page.props.user.likeGivenCount },
  { label: t('user.stats.bookmarks'), value: page.props.user.collectionCount },
])
const websiteUrl = computed(() => safeProfileUrl(page.props.user.website))
const socialProfileLinks = computed(() => socialKeys
  .map((key) => {
    const href = safeProfileUrl(page.props.user.externalInformation?.[key]?.link)
    return href
      ? {
          key,
          href,
          label: socialLabels[key],
          icon: socialIcons[key],
        }
      : null
  })
  .filter((item): item is NonNullable<typeof item> => Boolean(item)))

watch(
  () => [page.props.user.userId, page.props.section, page.props.activityTab, page.props.pagination.nextUrl],
  () => {
    contentGeneration++
    loadedContentPages = 1
    refreshedProps.value = null
    refreshingContent.value = false
    loadingMore.value = false
    isFollowing.value = page.props.user.isFollowing
    isMutualFollowing.value = page.props.user.isMutualFollowing
    coverUrl.value = page.props.user.profileCoverUrl || ''
    followError.value = ''
    activityTopics.value = [...page.props.topics]
    reposts.value = [...(page.props.reposts || [])]
    activities.value = [...page.props.activities]
    likes.value = [...page.props.likes]
    bookmarks.value = [...(page.props.bookmarks || [])]
    connections.value = isStandaloneConnections.value
      ? [...(page.props.section === 'following' ? page.props.following : page.props.followers)]
      : []
    pagination.value = page.props.pagination
    loadError.value = ''
    void nextTick(observeSentinel)
  },
  { immediate: true },
)

async function toggleFollow() {
  if (!page.props.canFollow || followLoading.value) return

  followLoading.value = true
  followError.value = ''
  try {
    const result = await followUser(page.props.user.userId, isFollowing.value)
    isFollowing.value = result.isFollowing
    isMutualFollowing.value = result.isMutualFollowing
    broadcastFollowChange(page.props.user.userId, result.isFollowing, result.isMutualFollowing)
    if (isFollowing.value && followCanReveal()) void refreshAfterFollowChange()
  } catch (error) {
    followError.value = error instanceof Error ? error.message : t('api.followFailed')
  } finally {
    followLoading.value = false
  }
}

// Whether following could open a section this viewer cannot see yet.
function followCanReveal() {
  return Object.values(visibility.value ?? {}).some(state => !state.visible && (state.reason === 'followers' || state.reason === 'mutual'))
}

// Following can reveal followers-only sections, so re-read the page instead
// of asking the viewer to reload (issue #1124). Unfollowing keeps what was
// already seen until the next read, which the server checks again.
async function refreshAfterFollowChange() {
  if (page.props.isOwnProfile) return
  const generation = ++contentGeneration
  loadingMore.value = false
  try {
    const payload = await fetchPage(new URL(`${window.location.pathname}${window.location.search}`, window.location.origin)) as PagePayload<UserProfileProps>
    if (generation !== contentGeneration || payload.props?.user?.userId !== page.props.user.userId) return
    const next = payload.props
    refreshedProps.value = next
    activityTopics.value = [...next.topics]
    reposts.value = [...(next.reposts || [])]
    activities.value = [...next.activities]
    likes.value = [...next.likes]
    if (isStandaloneConnections.value) connections.value = [...(page.props.section === 'following' ? next.following : next.followers)]
    pagination.value = next.pagination
    loadedContentPages = 1
    void nextTick(observeSentinel)
  } catch {
    // Keep the current view; the next navigation reads the server state.
  }
}

function activityText(activity: UserActivityPayload) {
  const label = activityLabel(activity)
  return activity.contentPreview ? `${label}: ${activity.contentPreview}` : label
}

function activityLabel(activity: UserActivityPayload) {
  if (activity.action === 1 || activity.label === 'signup') return t('user.activity.signup')
  if (activity.action === 2 || activity.label === 'post') return t('user.activity.post')
  if (activity.action === 3 || activity.label === 'like') return t('user.activity.like')
  if (activity.action === 4 || activity.label === 'follow') return t('user.activity.follow')
  if (activity.action === 5 || activity.label === 'comment') return t('user.activity.comment')
  return activity.label || t('user.activity.default')
}

function userTabLabel(key: string) {
  if (key === 'summary') return t('user.tabs.summary')
  if (key === 'activity') return t('user.tabs.activity')
  if (key === 'bookmarks') return t('user.tabs.bookmarks')
  if (key === 'badges') return t('user.tabs.badges')
  return key
}

function userActivityTabLabel(key: string) {
  if (key === 'timeline') return t('user.tabs.timeline')
  if (key === 'topics') return t('user.tabs.topics')
  if (key === 'reposts') return t('user.tabs.reposts')
  if (key === 'likes') return t('user.tabs.likes')
  if (key === 'bookmarks') return t('user.tabs.bookmarks')
  if (key === 'following') return t('user.tabs.following')
  if (key === 'followers') return t('user.tabs.followers')
  return key
}

function topicCategories(topic: TopicPayload) {
  return topic.categories.slice(0, 2)
}

// Re-fetch the loaded cursor window: merely merging would retain rejected rows
// or stale pending badges. The generation also invalidates in-flight pagination.
async function reconcileContent() {
  if (!page.layout.viewer?.isAuthenticated || page.layout.viewer.id !== page.props.user.userId || page.props.section !== 'activity' || page.props.activityTab !== 'topics') return
  const generation = ++contentGeneration
  const pageCount = loadedContentPages
  refreshingContent.value = true
  loadingMore.value = false
  let url = `/u/${page.props.user.userId}/activity/topics`
  let refreshed: TopicPayload[] = []
  let nextPagination = pagination.value
  let fetchedPages = 0
  try {
    while (url && fetchedPages < pageCount) {
      const payload = await fetchPage(new URL(url, window.location.origin)) as PagePayload<UserProfileProps>
      if (generation !== contentGeneration) return
      refreshed = mergeTopics(refreshed, payload.props.topics)
      nextPagination = payload.props.pagination
      fetchedPages++
      url = nextPagination.hasNext ? nextPagination.nextUrl : ''
    }
    activityTopics.value = refreshed
    pagination.value = nextPagination
    loadedContentPages = fetchedPages
    loadError.value = ''
  } catch (error) {
    if (generation === contentGeneration) loadError.value = error instanceof Error ? error.message : t('common.loadFailed')
  } finally {
    if (generation === contentGeneration) refreshingContent.value = false
  }
}

useContentUpdates(() => void reconcileContent(), () => !!page.layout.viewer?.isAuthenticated)

async function loadMore() {
  if (!isWaterfallTab.value || refreshingContent.value || loadingMore.value || !pagination.value.hasNext || !pagination.value.nextUrl) return

  const generation = contentGeneration
  loadingMore.value = true
  loadError.value = ''
  try {
    const payload = (await fetchPage(new URL(pagination.value.nextUrl, window.location.origin))) as PagePayload<UserProfileProps>
    if (generation !== contentGeneration) return
    if (isStandaloneConnections.value) {
      connections.value = mergeConnections(connections.value, page.props.section === 'following' ? payload.props.following : payload.props.followers)
    } else if (page.props.activityTab === 'topics') {
      activityTopics.value = mergeTopics(activityTopics.value, payload.props.topics)
      loadedContentPages++
    } else if (page.props.activityTab === 'reposts') {
      reposts.value = mergeReposts(reposts.value, payload.props.reposts || [])
    } else if (page.props.activityTab === 'likes') {
      likes.value = mergeLikes(likes.value, payload.props.likes)
    } else if (page.props.section === 'bookmarks' || page.props.activityTab === 'bookmarks') {
      bookmarks.value = mergeBookmarks(bookmarks.value, payload.props.bookmarks)
    } else {
      activities.value = mergeActivities(activities.value, payload.props.activities)
    }
    pagination.value = payload.props.pagination
  } catch (error) {
    if (generation === contentGeneration) loadError.value = error instanceof Error ? error.message : t('common.loadFailed')
  } finally {
    if (generation === contentGeneration) loadingMore.value = false
  }
}

function mergeTopics(current: TopicPayload[], incoming: TopicPayload[]) {
  const seen = new Set(current.map((topic) => topic.id))
  return [...current, ...incoming.filter((topic) => !seen.has(topic.id))]
}

function mergeReposts(current: UserRepostPayload[], incoming: UserRepostPayload[]) {
  const seen = new Set(current.map((repost) => repost.id))
  return [...current, ...incoming.filter((repost) => !seen.has(repost.id))]
}

function mergeActivities(current: UserActivityPayload[], incoming: UserActivityPayload[]) {
  const seen = new Set(current.map((activity) => activity.id))
  return [...current, ...incoming.filter((activity) => !seen.has(activity.id))]
}

function mergeLikes(current: UserLikePayload[], incoming: UserLikePayload[]) {
  const seen = new Set(current.map((like) => like.id))
  return [...current, ...incoming.filter((like) => !seen.has(like.id))]
}

// Topic and post bookmarks use independent action-table IDs.
function bookmarkKey(bookmark: UserBookmarkPayload) {
  return `${bookmark.type}:${bookmark.id}`
}

function mergeBookmarks(current: UserBookmarkPayload[], incoming: UserBookmarkPayload[]) {
  const seen = new Set(current.map(bookmarkKey))
  return [...current, ...incoming.filter((bookmark) => {
    const key = bookmarkKey(bookmark)
    if (seen.has(key)) return false
    seen.add(key)
    return true
  })]
}

function mergeConnections(current: UserConnectionPayload[], incoming: UserConnectionPayload[]) {
  const seen = new Set(current.map((connection) => connection.id))
  return [...current, ...incoming.filter((connection) => !seen.has(connection.id))]
}

async function toggleConnectionFollow(connection: UserConnectionPayload) {
  if (!page.layout.viewer.isAuthenticated || connection.isSelf || connection.id === page.props.user.userId || connectionLoading.value === connection.id) return

  connectionLoading.value = connection.id
  followError.value = ''
  try {
    const result = await followUser(connection.id, Boolean(connection.isFollowing))
    connection.isFollowing = result.isFollowing
    connection.isMutualFollowing = result.isMutualFollowing
    broadcastFollowChange(connection.id, result.isFollowing, result.isMutualFollowing)
  } catch (error) {
    followError.value = error instanceof Error ? error.message : t('api.followFailed')
  } finally {
    connectionLoading.value = null
  }
}

function observeSentinel() {
  observer?.disconnect()
  if (!isWaterfallTab.value || !loadMoreSentinel.value || !('IntersectionObserver' in window)) return
  observer = new IntersectionObserver(
    (entries) => {
      if (entries.some((entry) => entry.isIntersecting)) void loadMore()
    },
    { rootMargin: '480px 0px' },
  )
  observer.observe(loadMoreSentinel.value)
}

let offFollowChange: (() => void) | undefined

onMounted(() => {
  observeSentinel()
  // 用户卡片上的关注/取关广播回来时，同步本页按钮状态
  offFollowChange = onFollowChange(({ userId, isFollowing: following, isMutualFollowing: mutual }) => {
    if (userId !== page.props.user.userId) return
    const changed = isFollowing.value !== following || isMutualFollowing.value !== mutual
    if (!changed) return
    isFollowing.value = following
    isMutualFollowing.value = mutual
    if (following && followCanReveal()) void refreshAfterFollowChange()
  })
})
onActivated(() => {
  void nextTick(observeSentinel)
})
onDeactivated(() => {
  contentGeneration++
  loadingMore.value = false
  refreshingContent.value = false
  observer?.disconnect()
})
onBeforeUnmount(() => {
  contentGeneration++
  clearRepostInteractions()
  observer?.disconnect()
  offFollowChange?.()
})

function safeProfileUrl(value?: string) {
  const rawValue = value?.trim()
  if (!rawValue) return ''

  try {
    const parsed = new URL(rawValue)
    return parsed.protocol === 'http:' || parsed.protocol === 'https:' ? parsed.toString() : ''
  } catch {
    return ''
  }
}

</script>

<template>
    <article class="pb-12">
      <section v-if="isStandaloneConnections" class="gf-card">
        <div class="border-b border-line bg-base-200/40 px-4 py-4 sm:px-5">
          <a
            :href="`/u/${page.props.user.userId}`"
            :aria-label="t('user.connectionsBack', { name: displayName })"
            class="flex min-w-0 items-center gap-3 rounded-md border border-line bg-base-100 px-3 py-3 text-base font-semibold text-base-content hover:border-primary/30 hover:bg-info/10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/40"
          >
            <ArrowLeft class="h-4 w-4 shrink-0 text-base-content/55" aria-hidden="true" />
            <span class="min-w-0 break-words"><UserNickname :style-definition="page.props.user.decoration?.nicknameStyle">{{ displayName }}</UserNickname></span>
          </a>
        </div>
        <nav class="grid grid-cols-2 border-b border-line" :aria-label="t('user.connectionsLabel')">
          <a
            v-for="tab in connectionTabItems"
            :key="tab.key"
            :href="tab.url"
            class="inline-flex min-h-11 min-w-0 items-center justify-center gap-2 px-3 py-2 text-sm font-semibold"
            :class="tab.key === page.props.section ? 'text-primary shadow-[inset_0_-2px_0_var(--gf-color-primary)]' : 'text-base-content/55 hover:text-base-content'"
          >
            <UserPlus class="h-4 w-4 shrink-0" />
            <span class="break-words text-center">{{ tab.label }}</span>
            <template v-if="tabLock(tab.key)">
              <Lock class="h-3.5 w-3.5 shrink-0 opacity-70" aria-hidden="true" data-test="profile-tab-lock" />
              <span class="sr-only">{{ t(tabLock(tab.key) === 'hidden' ? 'user.privacy.tabHidden' : 'user.privacy.tabRestricted') }}</span>
            </template>
          </a>
        </nav>
        <p v-if="followError" class="px-4 pt-3 text-sm text-error sm:px-5">{{ followError }}</p>
        <div v-if="!isVisible(connectionVisibility)" class="p-4">
          <ProfileSectionPrivacy :state="connectionVisibility" v-bind="privacyProps" />
        </div>
        <template v-else>
        <div class="p-4">
          <ProfileSectionPrivacy class="mb-3" :state="connectionVisibility" v-bind="privacyProps" />
          <div class="divide-y divide-line">
            <div
              v-for="connection in activeConnections"
              :key="connection.id"
              class="flex min-w-0 flex-col gap-3 py-4 first:pt-0 last:pb-0 sm:flex-row sm:items-start sm:justify-between"
            >
              <a :href="connection.url" class="flex min-w-0 flex-1 gap-3">
                <UserAvatar :frame="connection.decoration?.avatarFrame" :src="connection.avatarUrl" :alt="connection.username" class="h-12 w-12 shrink-0 rounded-full object-cover" />
                <span class="min-w-0 break-words">
                  <span class="block break-words text-sm font-semibold text-base-content"><UserNickname :style-definition="connection.decoration?.nicknameStyle">{{ userDisplayName(connection.id, connection.username, connection.nickname) }}</UserNickname></span>
                  <span class="mt-0.5 block break-words text-xs text-base-content/55">@{{ connection.username }}</span>
                  <span class="mt-1 block whitespace-pre-wrap break-words text-sm leading-5 text-base-content/65">{{ connection.bio || t('user.noBio') }}</span>
                </span>
              </a>
              <button
                v-if="page.layout.viewer.isAuthenticated && !connection.isSelf && connection.id !== page.props.user.userId"
                type="button"
                class="gf-button gf-button-sm w-full max-w-full whitespace-normal break-words sm:w-auto sm:shrink-0"
                :class="connection.isFollowing ? 'bg-base-300 text-base-content hover:bg-base-300' : 'bg-primary text-primary-content hover:bg-primary'"
                :disabled="connectionLoading === connection.id"
                @click="toggleConnectionFollow(connection)"
              >
                <UserRoundCheck v-if="connection.isFollowing && connection.isMutualFollowing" class="h-4 w-4" />
                <UserPlus v-else class="h-4 w-4" />
                {{ connectionLoading === connection.id ? t('common.loading') : connection.isFollowing ? (connection.isMutualFollowing ? t('user.mutualFollowing') : t('user.following')) : t('user.follow') }}
              </button>
            </div>
          </div>
          <EmptyState v-if="!activeConnections.length" :icon="UserPlus" :title="t('user.emptyData')" />
        </div>
        <div v-if="pagination.hasNext || activeConnections.length" ref="loadMoreSentinel">
          <TopicListFooter
            :pagination="pagination"
            :loading-more="loadingMore"
            :has-topics="activeConnections.length > 0"
            :load-error="loadError"
            @load-more="loadMore"
          />
        </div>
        </template>
      </section>

      <section v-else class="gf-card overflow-hidden">
        <ProfileHeader
          :avatar-url="page.props.user.avatarUrl"
          :avatar-alt="page.props.user.username"
          :badge="page.props.user.wornBadge"
          :frame="page.props.user.decoration?.avatarFrame"
          :cover-url="coverUrl"
        >
          <template #identity>
            <div class="flex min-w-0 flex-wrap items-center gap-x-2 gap-y-1 sm:gap-y-2">
              <h1 class="truncate text-xl font-bold leading-tight tracking-tight text-base-content sm:text-2xl"><UserNickname :style-definition="page.props.user.decoration?.nicknameStyle">{{ displayName }}</UserNickname></h1>
              <PrivateNoteEditor v-if="!page.props.user.isAccountClosed" :user-id="page.props.user.userId" :username="page.props.user.username" />
              <span v-if="page.props.user.isAdmin" class="gf-badge gf-badge-warning rounded text-[11px]">Admin</span>
              <span v-if="page.props.user.isOnline" class="gf-badge gf-badge-success rounded text-[11px]">
                <Radio class="h-3 w-3" /> {{ t('user.online') }}
              </span>
            </div>
            <p class="mt-0.5 text-[13px] font-medium text-base-content/50 sm:mt-1">@{{ page.props.user.username }}</p>
            <p
              class="gf-profile-bio mt-2"
              :class="{ 'gf-profile-bio--empty': bioIsEmpty }"
            >
              {{ bioText }}
            </p>
            <aside v-if="showStandaloneSignature" class="gf-profile-signature" :aria-label="t('user.signatureLabel')">
              <div class="gf-profile-signature__row">
                <Feather class="gf-profile-signature__icon" aria-hidden="true" />
                <p class="gf-profile-signature__text">{{ page.props.user.signature }}</p>
              </div>
              <svg class="gf-profile-signature__squiggle" viewBox="0 0 100 8" preserveAspectRatio="none" aria-hidden="true">
                <path
                  d="M2 5 C 10 0, 18 8, 26 5 S 42 8, 50 5 S 66 8, 74 5 S 90 8, 98 5"
                  fill="none"
                  stroke="currentColor"
                  stroke-width="1.8"
                  stroke-linecap="round"
                />
              </svg>
            </aside>
          </template>
          <template #actions>
            <AgentProfileEditor v-if="page.props.canManageAgent" :key="page.props.user.userId" :user="page.props.user" @saved="router.go(0)" />
            <ProfileManageButton v-if="page.props.isOwnProfile" :href="page.props.settingsUrl" />
            <a
              v-else-if="page.props.canMessage"
              :href="page.props.messageUrl"
              class="gf-button gf-button-md gf-button-secondary"
            >
              <MessageSquare class="h-4 w-4" />
              {{ t('shell.nav.messages') }}
            </a>
            <button
              v-if="page.props.canFollow"
              type="button"
              class="gf-button gf-button-md"
              :class="isFollowing ? 'bg-base-300 text-base-content hover:bg-base-300' : 'bg-primary text-primary-content hover:bg-primary'"
              :disabled="followLoading"
              @click="toggleFollow"
            >
              <UserRoundCheck v-if="isFollowing && isMutualFollowing" class="h-4 w-4" />
              <UserPlus v-else class="h-4 w-4" />
              {{ followLoading ? t('common.loading') : isFollowing ? (isMutualFollowing ? t('user.mutualFollowing') : t('user.following')) : t('user.follow') }}
            </button>
          </template>
          <template #meta>
            <p v-if="followError" class="mt-3 text-sm text-error">{{ followError }}</p>

            <div class="mt-3 flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
              <div class="flex flex-wrap items-center gap-x-5 gap-y-2 text-xs text-base-content/55">
                <span class="inline-flex items-center gap-1.5"><CalendarDays class="h-3.5 w-3.5" /> {{ t('user.joinedAt', { date: formatDate(page.props.user.createdAt) }) }}</span>
                <span v-if="page.props.user.lastActiveTime" class="inline-flex min-w-0 flex-wrap break-words leading-5">{{ t('user.lastActive', { time: timeAgo(page.props.user.lastActiveTime) }) }}</span>
                <div class="flex basis-full min-w-0 flex-wrap items-center gap-x-2 gap-y-1 sm:basis-auto sm:flex-nowrap">
                  <a
                    :href="`/u/${page.props.user.userId}/following`"
                    class="inline-flex min-w-0 flex-wrap items-baseline gap-x-1.5 gap-y-0.5 rounded-md px-1.5 py-1 text-xs font-medium text-base-content/65 outline-none transition-colors hover:bg-base-200/70 hover:text-primary hover:underline hover:underline-offset-2 focus-visible:bg-base-200/70 focus-visible:text-primary focus-visible:ring-2 focus-visible:ring-primary/40"
                  >
                    <span>{{ t('user.tabs.following') }}</span>
                    <span class="text-sm font-semibold tabular-nums text-base-content">{{ formatNumber(page.props.user.followingCount) }}</span>
                  </a>
                  <a
                    :href="`/u/${page.props.user.userId}/followers`"
                    class="inline-flex min-w-0 flex-wrap items-baseline gap-x-1.5 gap-y-0.5 rounded-md px-1.5 py-1 text-xs font-medium text-base-content/65 outline-none transition-colors hover:bg-base-200/70 hover:text-primary hover:underline hover:underline-offset-2 focus-visible:bg-base-200/70 focus-visible:text-primary focus-visible:ring-2 focus-visible:ring-primary/40"
                  >
                    <span>{{ t('user.tabs.followers') }}</span>
                    <span class="text-sm font-semibold tabular-nums text-base-content">{{ formatNumber(page.props.user.followerCount) }}</span>
                  </a>
                </div>
              </div>

              <div v-if="websiteUrl || socialProfileLinks.length" class="flex flex-wrap items-center gap-0.5 sm:justify-end">
                <a
                  v-if="websiteUrl"
                  :href="websiteUrl"
                  target="_blank"
                  rel="noopener noreferrer ugc"
                  class="group relative inline-flex h-8 w-8 items-center justify-center rounded-md text-icon-muted transition hover:bg-base-200 hover:text-primary"
                  :title="page.props.user.websiteName || page.props.user.website"
                  :aria-label="page.props.user.websiteName || page.props.user.website"
                >
                  <Bird class="h-5 w-5" />
                  <span class="gf-tooltip pointer-events-none absolute bottom-full left-0 z-10 mb-2 w-max max-w-[min(24rem,calc(100vw-3rem))] break-all whitespace-normal text-left opacity-0 transition-opacity group-hover:opacity-100 group-focus-visible:opacity-100 sm:left-auto sm:right-0">
                    {{ page.props.user.websiteName || page.props.user.website }}
                  </span>
                </a>
                <a
                  v-for="item in socialProfileLinks"
                  :key="item.key"
                  :href="item.href"
                  target="_blank"
                  rel="noopener noreferrer ugc"
                  class="group relative inline-flex h-8 w-8 items-center justify-center rounded-md text-icon-muted transition hover:bg-base-200 hover:text-primary"
                  :title="item.label"
                  :aria-label="item.label"
                >
                  <svg class="h-4 w-4 fill-current" role="img" viewBox="0 0 24 24" aria-hidden="true">
                    <path :d="item.icon.path" />
                  </svg>
                  <span class="gf-tooltip pointer-events-none absolute bottom-full left-1/2 z-10 mb-2 max-w-40 -translate-x-1/2 truncate opacity-0 transition-opacity group-hover:opacity-100 group-focus-visible:opacity-100">
                    {{ item.label }}
                  </span>
                </a>
              </div>
            </div>
          </template>
        </ProfileHeader>

        <ProfileTabs :tabs="tabItems" />

        <div v-if="page.props.section === 'summary'" class="p-4">
          <ProfileStats :items="profileStats" />

          <div class="grid gap-5 pt-4 lg:grid-cols-[minmax(0,1fr)_300px]">
            <section class="min-w-0">
              <h2 class="mb-2 text-sm font-semibold text-base-content/75">{{ t('user.summarySections.recentTopics') }}</h2>
              <ProfileSectionPrivacy compact :state="visibility?.profileTopics" v-bind="privacyProps" />
              <div v-if="isVisible(visibility?.profileTopics)" class="divide-y divide-line">
                <a
                  v-for="topic in visibleTopics"
                  :key="topic.id"
                  :href="topic.url"
                  class="grid gap-2 py-3 sm:grid-cols-[minmax(0,1fr)_72px_88px] sm:items-center"
                >
                  <div class="min-w-0">
                    <div class="flex min-w-0 flex-wrap items-center gap-2">
                      <span v-if="topic.title" class="truncate text-[15px] font-semibold text-base-content">{{ topic.title }}</span>
                      <span
                        v-for="category in topicCategories(topic)"
                        :key="category.id"
                        class="gf-badge gf-badge-muted h-5 gap-1 text-[11px] font-normal"
                      >
                        <span class="h-1.5 w-1.5 rounded-full" :style="{ backgroundColor: category.color }" />
                        {{ category.name }}
                      </span>
                    </div>
                    <p class="mt-1 truncate text-sm text-base-content/55">{{ topicDescription(topic) }}</p>
                  </div>
                  <span class="hidden text-center text-sm font-semibold tabular-nums text-base-content/75 sm:block">{{ formatNumber(topic.replyCount) }}</span>
                  <span class="hidden text-right text-xs font-medium text-base-content/55 sm:block">{{ timeAgo(topic.lastUpdateTime) }}</span>
                </a>
              </div>
              <EmptyState v-if="isVisible(visibility?.profileTopics) && !visibleTopics.length" :icon="FileText" :title="t('user.emptyTopics')" />
            </section>

            <aside class="min-w-0 space-y-5">
              <section v-if="visibleBadges.length" class="border-b border-line pb-5 lg:border-b-0">
                <h2 class="mb-3 text-sm font-semibold text-base-content/75">{{ t('user.summarySections.recentBadges') }}</h2>
                <div class="flex flex-wrap gap-x-3 gap-y-2">
                  <div
                    v-for="badge in visibleBadges"
                    :key="badge.code"
                    class="group flex w-16 flex-col items-center gap-1"
                    :title="badge.description"
                  >
                    <span
                      class="flex h-10 w-10 items-center justify-center ring-1 ring-inset transition group-hover:-translate-y-0.5 group-hover:shadow-sm"
                      :class="badgeClass(badge.color, badge.level)"
                      style="clip-path: polygon(25% 5%, 75% 5%, 100% 50%, 75% 95%, 25% 95%, 0 50%)"
                    >
                      <img :src="badgeIconURL(badge)" :alt="badge.name" class="h-5 w-5 object-contain" />
                    </span>
                    <span class="w-full truncate text-center text-[10px] font-semibold text-base-content/75">{{ badge.name }}</span>
                  </div>
                </div>
              </section>

              <section v-if="view.activities.length">
                <h2 class="mb-2 text-sm font-semibold text-base-content/75">{{ t('user.summarySections.recentActivity') }}</h2>
                <div class="divide-y divide-line">
                  <a
                    v-for="activity in view.activities"
                    :key="activity.id"
                    :href="activity.url || '#'"
                    class="flex gap-3 py-3"
                  >
                    <span class="mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-md bg-base-300 text-base-content/55">
                      <PenLine v-if="activity.action === 2" class="h-4 w-4" />
                      <Heart v-else-if="activity.action === 3" class="h-4 w-4" />
                      <UserPlus v-else-if="activity.action === 4" class="h-4 w-4" />
                      <MessageCircle v-else-if="activity.action === 5" class="h-4 w-4" />
                      <FileText v-else class="h-4 w-4" />
                    </span>
                    <span class="min-w-0">
                      <span class="block truncate text-sm font-semibold text-base-content">{{ activityText(activity) }}</span>
                      <time class="mt-1 block text-xs text-base-content/55">{{ formatDateTime(activity.createdAt) }}</time>
                    </span>
                  </a>
                </div>
              </section>
            </aside>
          </div>
        </div>

        <div v-else-if="page.props.section === 'activity'">
          <div class="flex items-stretch overflow-x-auto border-b border-line">
            <a
              v-for="tab in activityTabItems"
              :key="tab.key"
              :href="tab.url"
              class="inline-flex h-10 min-w-0 flex-1 shrink-0 items-center justify-center gap-1.5 whitespace-nowrap px-2 text-sm font-medium"
              :class="tab.active ? 'text-primary shadow-[inset_0_-2px_0_var(--gf-color-primary)]' : 'text-base-content/55 hover:text-base-content'"
            >
              <List v-if="tab.key === 'timeline'" class="h-4 w-4 shrink-0" />
              <FileText v-else-if="tab.key === 'topics'" class="h-4 w-4 shrink-0" />
              <Repeat2 v-else-if="tab.key === 'reposts'" class="h-4 w-4 shrink-0" />
              <Heart v-else-if="tab.key === 'likes'" class="h-4 w-4 shrink-0" />
              <UserPlus v-else-if="tab.key === 'following'" class="h-4 w-4 shrink-0" />
              <UserRound v-else class="h-4 w-4 shrink-0" />
              {{ tab.label }}
              <template v-if="tabLock(tab.key)">
                <Lock class="h-3.5 w-3.5 shrink-0 opacity-70" aria-hidden="true" data-test="profile-tab-lock" />
                <span class="sr-only">{{ t(tabLock(tab.key) === 'hidden' ? 'user.privacy.tabHidden' : 'user.privacy.tabRestricted') }}</span>
              </template>
            </a>
          </div>

          <div v-if="!isVisible(activityVisibility)" class="p-4">
            <ProfileSectionPrivacy :state="activityVisibility" v-bind="privacyProps" />
          </div>
          <template v-else>
          <div v-if="page.props.isOwnProfile && activityVisibility?.audience && activityVisibility.audience !== 'everyone'" class="px-4 pt-4">
            <ProfileSectionPrivacy :state="activityVisibility" v-bind="privacyProps" />
          </div>
          <div v-if="page.props.activityTab === 'timeline'">
            <div class="space-y-3 p-4">
              <a
                v-for="activity in activities"
                :key="activity.id"
                :href="activity.url || '#'"
                class="flex gap-3 rounded-md border border-line p-3 hover:border-primary/20 hover:bg-info/10"
              >
                <span class="mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-md bg-base-300 text-base-content/55">
                  <PenLine v-if="activity.action === 2" class="h-4 w-4" />
                  <Heart v-else-if="activity.action === 3" class="h-4 w-4" />
                  <UserPlus v-else-if="activity.action === 4" class="h-4 w-4" />
                  <MessageCircle v-else-if="activity.action === 5" class="h-4 w-4" />
                  <FileText v-else class="h-4 w-4" />
                </span>
                <span class="min-w-0">
                  <span class="block truncate text-sm font-semibold text-base-content">{{ activityText(activity) }}</span>
                  <time class="mt-1 block text-xs text-base-content/55">{{ formatDateTime(activity.createdAt) }}</time>
                </span>
              </a>
              <EmptyState v-if="!hasActivities" :icon="MessageCircle" :title="t('user.emptyActivity')" />
            </div>
            <div v-if="pagination.hasNext || hasActivities" ref="loadMoreSentinel">
              <TopicListFooter
                :pagination="pagination"
                :loading-more="loadingMore"
                :has-topics="hasActivities"
                :load-error="loadError"
                @load-more="loadMore"
              />
            </div>
          </div>

          <div v-else-if="page.props.activityTab === 'topics'">
            <TopicList :topics="activityTopics">
              <template #empty>
                <EmptyState v-if="!hasActivityTopics" :icon="FileText" :title="t('user.emptyTopics')" />
              </template>
            </TopicList>
            <div v-if="pagination.hasNext || hasActivityTopics" ref="loadMoreSentinel">
              <TopicListFooter
                :pagination="pagination"
                :loading-more="loadingMore"
                :has-topics="hasActivityTopics"
                :load-error="loadError"
                @load-more="loadMore"
              />
            </div>
          </div>

          <div v-else-if="page.props.activityTab === 'reposts'">
            <div class="space-y-4 p-4">
              <div
                v-for="repost in reposts"
                :key="repost.id"
                data-test="user-repost-item"
                class="gf-card group relative overflow-hidden [&_a.gf-topic-chip]:pointer-events-auto [&_a.gf-topic-chip]:relative [&_a.gf-topic-chip]:z-10 [&_.gf-quoted-topic-card]:pointer-events-auto [&_.gf-quoted-topic-card]:relative [&_.gf-quoted-topic-card]:z-10"
              >
                <div class="flex items-center gap-1.5 px-3.5 pt-3 text-xs font-medium text-base-content/55" data-test="repost-attribution">
                  <Repeat2 class="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
                  <span>{{ page.props.isOwnProfile ? t('user.repostedByYou') : t('user.repostedBy', { name: displayName }) }}</span>
                  <span aria-hidden="true">·</span>
                  <time class="tabular-nums">{{ timeAgo(repost.repostedAt) }}</time>
                </div>
                <TopicFeedPreview :topic="repost.topic" :sticker-urls="repostStickerUrls" compact :show-stats="false" class="pointer-events-none" />
                <a
                  :href="repost.topic.url"
                  class="absolute inset-0 outline-none focus-visible:ring-2 focus-visible:ring-primary/50"
                  :aria-label="topicDisplayLabel(repost.topic.id, repost.topic.title, repost.topic.description)"
                />
                <TopicCardActions
                  :topic="repost.topic"
                  :interaction="repostInteractions.get(repost.topic.id)"
                  class="relative px-3.5 pb-3"
                />
              </div>
              <EmptyState v-if="!hasReposts" :icon="Repeat2" :title="t('user.emptyReposts')" />
            </div>
            <div v-if="pagination.hasNext || hasReposts" ref="loadMoreSentinel">
              <TopicListFooter
                :pagination="pagination"
                :loading-more="loadingMore"
                :has-topics="hasReposts"
                :load-error="loadError"
                @load-more="loadMore"
              />
            </div>
          </div>

          <div v-else-if="page.props.activityTab === 'likes'">
            <div class="space-y-3 p-4">
              <a
                v-for="like in likes"
                :key="like.id"
                :href="like.url"
                class="flex min-w-0 gap-3 rounded-md border border-line p-3 hover:border-primary/20 hover:bg-info/10"
              >
                <span class="mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-md bg-base-300 text-base-content/55">
                  <Heart class="h-4 w-4" />
                </span>
                <span class="min-w-0">
                  <span class="block text-xs font-medium text-base-content/55">{{ t('user.activity.like') }}</span>
                  <span class="mt-0.5 block truncate text-sm font-semibold text-base-content">{{ topicDisplayLabel(like.id, like.title, like.excerpt) }}</span>
                  <time class="mt-1 block text-xs text-base-content/55">{{ formatDateTime(like.likedAt) }}</time>
                </span>
              </a>
              <EmptyState v-if="!hasLikes" :icon="Heart" :title="t('user.emptyData')" />
            </div>
            <div v-if="pagination.hasNext || hasLikes" ref="loadMoreSentinel">
              <TopicListFooter
                :pagination="pagination"
                :loading-more="loadingMore"
                :has-topics="hasLikes"
                :load-error="loadError"
                @load-more="loadMore"
              />
            </div>
          </div>

          <div v-else-if="page.props.activityTab === 'bookmarks'">
            <div class="space-y-3 p-4">
              <a
                v-for="bookmark in bookmarks"
                :key="bookmarkKey(bookmark)"
                :href="bookmark.url"
                class="flex min-w-0 gap-3 rounded-md border border-line p-3 hover:border-primary/20 hover:bg-info/10"
              >
                <span class="mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-md bg-base-300 text-base-content/55">
                  <Bookmark class="h-4 w-4" />
                </span>
                <span class="min-w-0">
                  <span class="flex min-w-0 items-center gap-1.5 text-xs font-medium text-base-content/55">
                    <span v-if="bookmark.type === 'post'" class="gf-badge gf-badge-muted h-4 gap-0.5 px-1.5 text-[10px] font-bold tabular-nums">#{{ bookmark.postNo }}</span>
                    {{ t('user.tabs.bookmarks') }}
                  </span>
                  <span class="mt-0.5 block truncate text-sm font-semibold text-base-content">{{ topicDisplayLabel(bookmark.id, bookmark.title, bookmark.excerpt) }}</span>
                  <span
                    v-if="bookmark.type === 'post' && bookmark.excerpt"
                    class="mt-0.5 line-clamp-2 text-xs leading-5 text-base-content/55"
                  >
                    {{ bookmark.excerpt }}
                  </span>
                  <time class="mt-1 block text-xs text-base-content/55">{{ formatDateTime(bookmark.bookmarkedAt) }}</time>
                </span>
              </a>
              <EmptyState v-if="!hasBookmarks && !pagination.hasNext" :icon="Bookmark" :title="t('user.emptyData')" />
            </div>
            <div v-if="pagination.hasNext || hasBookmarks" ref="loadMoreSentinel">
              <TopicListFooter
                :pagination="pagination"
                :loading-more="loadingMore"
                :has-topics="hasBookmarks"
                :load-error="loadError"
                @load-more="loadMore"
              />
            </div>
          </div>

          <div v-else class="grid gap-3 p-4 sm:grid-cols-2 xl:grid-cols-3">
            <a
              v-for="item in activeConnections"
              :key="item.id"
              :href="item.url"
              class="flex min-w-0 gap-3 rounded-md border border-line p-3 hover:border-primary/20 hover:bg-info/10"
            >
              <UserAvatar :frame="item.decoration?.avatarFrame" :src="item.avatarUrl" :alt="item.username" class="h-10 w-10 shrink-0 rounded-full object-cover" />
              <span class="min-w-0 break-words">
                <span class="block break-words text-sm font-semibold text-base-content"><UserNickname :style-definition="item.decoration?.nicknameStyle">{{ userDisplayName(item.id, item.username, item.nickname) }}</UserNickname></span>
                <span class="block break-words text-xs text-base-content/55">@{{ item.username }}</span>
                <span class="mt-1 block whitespace-pre-wrap break-words text-xs text-base-content/55">{{ item.bio || t('user.noBio') }}</span>
              </span>
            </a>
          </div>
          <EmptyState v-if="(page.props.activityTab === 'following' || page.props.activityTab === 'followers') && activeConnections.length === 0" :icon="UserPlus" :title="t('user.emptyData')" />
          </template>
        </div>

        <div v-else-if="page.props.section === 'bookmarks'">
          <div class="space-y-3 p-4">
            <a
              v-for="bookmark in bookmarks"
              :key="bookmarkKey(bookmark)"
              :href="bookmark.url"
              class="flex min-w-0 gap-3 rounded-md border border-line p-3 hover:border-primary/20 hover:bg-info/10"
            >
              <span class="mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-md bg-base-300 text-base-content/55">
                <Bookmark class="h-4 w-4" />
              </span>
              <span class="min-w-0">
                <span class="flex min-w-0 items-center gap-1.5 text-xs font-medium text-base-content/55">
                  <span v-if="bookmark.type === 'post'" class="gf-badge gf-badge-muted h-4 gap-0.5 px-1.5 text-[10px] font-bold tabular-nums">#{{ bookmark.postNo }}</span>
                  {{ t('user.tabs.bookmarks') }}
                </span>
                <span class="mt-0.5 block truncate text-sm font-semibold text-base-content">{{ bookmark.title }}</span>
                <span
                  v-if="bookmark.type === 'post' && bookmark.excerpt"
                  class="mt-0.5 line-clamp-2 text-xs leading-5 text-base-content/55"
                >
                  {{ bookmark.excerpt }}
                </span>
                <time class="mt-1 block text-xs text-base-content/55">{{ formatDateTime(bookmark.bookmarkedAt) }}</time>
              </span>
            </a>
            <EmptyState v-if="!hasBookmarks && !pagination.hasNext" :icon="Bookmark" :title="t('user.emptyData')" />
          </div>
          <div v-if="pagination.hasNext || hasBookmarks" ref="loadMoreSentinel">
            <TopicListFooter
              :pagination="pagination"
              :loading-more="loadingMore"
              :has-topics="hasBookmarks"
              :load-error="loadError"
              @load-more="loadMore"
            />
          </div>
        </div>

        <div v-else class="p-4">
          <div class="grid gap-3 sm:grid-cols-3 lg:grid-cols-4">
            <div
              v-for="badge in page.props.badges"
              :key="badge.code"
              class="flex min-w-0 items-center gap-3 rounded-md border border-line p-3"
              :title="badge.description"
            >
              <span
                class="flex h-11 w-11 shrink-0 items-center justify-center ring-1 ring-inset"
                :class="badgeClass(badge.color, badge.level)"
                style="clip-path: polygon(25% 5%, 75% 5%, 100% 50%, 75% 95%, 25% 95%, 0 50%)"
              >
                <img :src="badgeIconURL(badge)" :alt="badge.name" class="h-5 w-5 object-contain" />
              </span>
              <span class="min-w-0">
                <span class="block truncate text-sm font-semibold text-base-content">{{ badge.name }}</span>
                <span class="mt-0.5 block truncate text-xs text-base-content/55">{{ badge.description }}</span>
              </span>
            </div>
          </div>
          <EmptyState v-if="!page.props.badges.length" :icon="FileText" :title="t('user.emptyData')" />
        </div>
      </section>
    </article>
</template>
