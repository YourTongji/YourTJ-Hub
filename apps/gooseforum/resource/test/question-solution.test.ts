import { describe, it, expect } from 'vitest'
import { effectScope, nextTick, ref } from 'vue'
import type { PagePayload, TopicDetailProps, TopicPayload } from '@gooseforum/client'
import { applyQuestionSolution, isQuestionList, publishQuestionState, useQuestionUpdates } from '../src/site/utils/question-resolution'

function retained(rows: Partial<TopicPayload>[], sort = 'latest') {
  const topics = ref(rows as TopicPayload[])
  const scope = effectScope()
  scope.run(() => useQuestionUpdates(topics, () => sort))
  return { topics, stop: () => scope.stop() }
}

describe('question status in retained feeds', () => {
  it('updates the question and available quotes without exposing hidden quotes or modifying other posts', async () => {
    const { topics, stop } = retained([
      { id: 1, contentType: 1 },
      { id: 2, quotedTopic: { id: 1 } as TopicPayload['quotedTopic'] },
      { id: 3, quotedTopic: { id: 1, unavailable: true } as TopicPayload['quotedTopic'] },
      { id: 4, contentType: 3 },
      { id: 5, contentType: 1 },
    ])
    publishQuestionState(1, true)
    publishQuestionState(5, true)
    await nextTick()
    expect(topics.value[0].solved).toBe(true)
    expect(topics.value[1].quotedTopic?.solved).toBe(true)
    expect(topics.value[2].quotedTopic).toEqual({ id: 1, unavailable: true })
    expect(topics.value[3].solved).toBeUndefined()
    expect(topics.value[4].solved).toBe(true)
    stop()
    const fresh = retained([{ id: 5, contentType: 1, solved: false }])
    await nextTick()
    expect(fresh.topics.value[0].solved).toBe(false)
    fresh.stop()
  })

  it.each(['solved', 'unsolved'])('removes non-matching rows from %s without inserting unknown topics', async (sort) => {
    expect(isQuestionList('latest')).toBe(false)
    expect(isQuestionList(sort)).toBe(true)
    const { topics, stop } = retained([{ id: 4, contentType: 1, solved: sort === 'solved' }], sort)
    publishQuestionState(4, sort !== 'solved')
    await nextTick()
    publishQuestionState(10, sort === 'solved')
    await nextTick()
    expect(topics.value).toEqual([])
    stop()
  })
})

describe('question owner actions after reopening', () => {
  function detail(solved: boolean, allowed = true, id = 42) {
    return { topic: { id, solved }, permissions: { canSetSolved: allowed } } as TopicDetailProps
  }

  function response(props: TopicDetailProps, viewer = 8) {
    return { component: 'topic.detail', props, layout: { viewer: { id: viewer } } } as PagePayload
  }

  it.each([true, false])('requires a fresh permission even when the last reply was removed (allowed=%s)', async allowed => {
    const view = ref(detail(true))
    const pending = applyQuestionSolution(view, false, () => 8, async id => {
      expect(id).toBe(42)
      return response(detail(false, allowed))
    })
    expect(view.value.topic.solved).toBe(false)
    expect(view.value.permissions.canSetSolved).toBe(false)
    await pending
    expect(view.value.permissions.canSetSolved).toBe(allowed)
  })

  it('keeps the confirmed state and hides the action when refresh fails', async () => {
    const view = ref(detail(true))
    await applyQuestionSolution(view, false, () => 8, async () => { throw new Error('offline') })
    expect(view.value).toEqual(detail(false, false))
  })

  it('ignores stale responses, page replacements, and changes of account', async () => {
    for (const stale of [response(detail(true)), response(detail(false, true, 43)), response(detail(false), 9)]) {
      const view = ref(detail(true))
      await applyQuestionSolution(view, false, () => 8, async () => stale)
      expect(view.value.permissions.canSetSolved).toBe(false)
    }
    const view = ref(detail(true))
    let viewer = 8
    const first = applyQuestionSolution(view, false, () => viewer, async () => response(detail(false)))
    viewer = 9
    await first
    expect(view.value.permissions.canSetSolved).toBe(false)
    const replaced = view.value
    const second = applyQuestionSolution(view, false, () => viewer, async () => response(detail(false), 9))
    view.value = detail(false, false)
    await second
    expect(view.value.permissions.canSetSolved).toBe(false)
    expect(replaced.permissions.canSetSolved).toBe(false)
  })
})
