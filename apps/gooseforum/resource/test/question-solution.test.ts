import { describe, it, expect } from 'vitest'
import { effectScope, nextTick, ref } from 'vue'
import type { TopicPayload } from '@gooseforum/client'
import { enqueueSolutionWrite, isQuestionList, publishQuestionState, useQuestionUpdates } from '../src/site/utils/question-resolution'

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

  it('serializes solution writes per topic so responses cannot overwrite each other', async () => {
    const order: string[] = []
    let release!: () => void
    const gate = new Promise<void>((resolve) => { release = resolve })
    const first = enqueueSolutionWrite(7, async () => {
      order.push('start-1')
      await gate
      order.push('end-1')
      return 1
    })
    const second = enqueueSolutionWrite(7, async () => {
      order.push('start-2')
      return 2
    })
    await new Promise((resolve) => setTimeout(resolve, 0))
    expect(order).toEqual(['start-1'])
    release()
    expect(await first).toBe(1)
    expect(await second).toBe(2)
    expect(order).toEqual(['start-1', 'end-1', 'start-2'])
  })
})
