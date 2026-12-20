import { shallowRef, watch, type Ref } from 'vue'
import type { TopicPayload } from '@gooseforum/client'
import { firstPageUrl } from './home-feed-refresh'

export function isQuestionList(sort: string) {
  return sort === 'solved' || sort === 'unsolved'
}

// Home and category can stay mounted behind a detail route. Patch only rows
// already accessible to that viewer. The server decides membership on reload.
const changed = shallowRef<{ id: number; solved: boolean }>()
export function publishQuestionState(id: number, solved: boolean) {
  changed.value = { id, solved }
}

// A change on either side of the filter can shift every later offset.
// Queue page one as the next request so even a failed reload can be retried
// from the normal list footer. Never append using the old page-two URL.
export function restartQuestions(pageUrl: string) {
  const first = firstPageUrl(pageUrl, window.location.origin)
  return { page: 0, nextPage: 1, hasNext: true, nextUrl: first.pathname + first.search }
}

export function useQuestionUpdates(topics: Ref<TopicPayload[]>, sort: () => string, invalidate?: () => void) {
  watch(changed, (state) => {
    if (!state) return
    const { id, solved } = state
    const current = sort()
    topics.value = topics.value.flatMap((topic) => {
      if (topic.id === id && topic.contentType === 1) {
        if (isQuestionList(current) && solved !== (current === 'solved')) return []
        return [{ ...topic, solved }]
      }
      if (topic.quotedTopic?.id === id && !topic.quotedTopic.unavailable) {
        return [{ ...topic, quotedTopic: { ...topic.quotedTopic, solved } }]
      }
      return [topic]
    })
    if (isQuestionList(current)) invalidate?.()
  }, { flush: 'sync' })
}
