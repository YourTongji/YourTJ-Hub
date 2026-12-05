import { reactive } from 'vue'
import type { TopicPayload } from '@gooseforum/client'
import { bookmarkTopic, likeTopic, repostTopic } from '@/runtime/api'

// Owned by the list, so recycling a card never releases its pending action.
// Each field follows fresh payloads independently; a viewer change invalidates
// the owner before any response can write into the next viewer's list.
export function createTopicCardInteraction(initial: TopicPayload, t: (key: string) => string) {
  let source = initial
  let active = true
  let generation = 0
  const state = reactive({
    liked: initial.liked,
    bookmarked: initial.bookmarked,
    reposted: initial.reposted,
    likeCount: initial.likeCount,
    repostCount: initial.repostCount ?? 0,
    actingLike: false,
    actingBookmark: false,
    actingRepost: false,
    error: '',
  })

  function sync(next: TopicPayload) {
    if (
      next.id !== source.id
      || (next.liked === undefined && source.liked !== undefined)
      || (next.reposted === undefined && source.reposted !== undefined)
    ) {
      generation++
      state.actingLike = false
      state.actingBookmark = false
      state.actingRepost = false
      state.error = ''
    }
    source = next
    if (!state.actingLike) {
      state.liked = next.liked
      state.likeCount = next.likeCount
    }
    if (!state.actingBookmark) state.bookmarked = next.bookmarked
    if (!state.actingRepost) {
      state.reposted = next.reposted
      state.repostCount = next.repostCount ?? 0
    }
  }

  function redirectToLogin() {
    const current = `${window.location.pathname}${window.location.search}${window.location.hash}`
    window.location.href = `/login?redirect=${encodeURIComponent(current)}`
  }

  async function toggle(bookmark: boolean) {
    const busy = bookmark ? 'actingBookmark' : 'actingLike'
    const field = bookmark ? 'bookmarked' : 'liked'
    if (!active || state[busy]) return
    if (state[field] === undefined) {
      redirectToLogin()
      return
    }
    const requestGeneration = generation
    const target = !state[field]
    state[busy] = true
    state[field] = target
    state.error = ''
    if (!bookmark) state.likeCount = Math.max(0, state.likeCount + (target ? 1 : -1))
    try {
      const success = await (bookmark ? bookmarkTopic : likeTopic)(source.id, target ? 1 : 2, source)
      if (!active || requestGeneration !== generation) return
      if (!success) throw new Error(t(bookmark ? 'api.bookmarkFailed' : 'api.likeFailed'))
      source[field] = target
      if (!bookmark) source.likeCount = state.likeCount
    } catch (error) {
      if (!active || requestGeneration !== generation) return
      // source is the latest authoritative payload, including a refresh that
      // completed while this action was pending. Never roll back the other field.
      state[field] = source[field]
      if (!bookmark) state.likeCount = source.likeCount
      state.error = error instanceof Error ? error.message : t(bookmark ? 'api.bookmarkFailed' : 'api.likeFailed')
    } finally {
      if (active && requestGeneration === generation) state[busy] = false
    }
  }

  async function toggleRepost() {
    if (!active || state.actingRepost) return
    if (state.reposted === undefined) {
      redirectToLogin()
      return
    }
    const requestGeneration = generation
    const target = !state.reposted
    state.actingRepost = true
    state.reposted = target
    state.repostCount = Math.max(0, state.repostCount + (target ? 1 : -1))
    state.error = ''
    try {
      const result = await repostTopic(source.id, target ? 1 : 2, source)
      if (!active || requestGeneration !== generation) return
      if (!result || typeof result.reposted !== 'boolean') {
        throw new Error(t('api.repostFailed'))
      }
      state.reposted = result.reposted
      state.repostCount = result.repostCount
      source.reposted = result.reposted
      source.repostCount = result.repostCount
    } catch (error) {
      if (!active || requestGeneration !== generation) return
      state.reposted = source.reposted
      state.repostCount = source.repostCount ?? 0
      state.error = error instanceof Error ? error.message : t('api.repostFailed')
    } finally {
      if (active && requestGeneration === generation) state.actingRepost = false
    }
  }

  return { state, sync, toggle, toggleRepost, dispose: () => { active = false } }
}

export type TopicCardInteraction = ReturnType<typeof createTopicCardInteraction>
