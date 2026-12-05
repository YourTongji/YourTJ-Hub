// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { repostTopic, submitTopicResult } from '../src/runtime/api'
import type { TopicPayload } from '@gooseforum/client'

describe('repost & quote runtime API', () => {
  const originalFetch = globalThis.fetch

  beforeEach(() => {
    globalThis.fetch = vi.fn()
  })

  afterEach(() => {
    globalThis.fetch = originalFetch
    vi.restoreAllMocks()
  })

  it('repostTopic sends topicId, action and feed telemetry headers to /api/forum/topics/repost', async () => {
    vi.mocked(globalThis.fetch).mockResolvedValueOnce(new Response(
      JSON.stringify({ code: 0, result: { reposted: true, repostCount: 5 } }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    ))

    const topic = { id: 42, feedTrace: 'trace-1', feedPosition: 3 } as TopicPayload
    const res = await repostTopic(42, 1, topic)

    expect(res).toEqual({ reposted: true, repostCount: 5 })
    const [url, init] = vi.mocked(globalThis.fetch).mock.calls[0]!
    expect(url).toBe('/api/forum/topics/repost')
    expect(init?.method).toBe('POST')
    expect(JSON.parse(String(init?.body))).toEqual({ topicId: 42, action: 1 })
  })

  it('submitTopicResult forwards optional quoteTopicId to /api/forum/topics/write', async () => {
    vi.mocked(globalThis.fetch).mockResolvedValueOnce(new Response(
      JSON.stringify({ code: 0, result: 123 }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    ))

    const res = await submitTopicResult({
      topicId: 0,
      title: '',
      content: 'Quote body',
      categoryId: [1],
      topicStatus: 1,
      contentType: 2,
      quoteTopicId: 88,
    })

    expect(res).toEqual({ id: 123, pendingReview: false })
    const [url, init] = vi.mocked(globalThis.fetch).mock.calls[0]!
    expect(url).toBe('/api/forum/topics/write')
    expect(JSON.parse(String(init?.body))).toMatchObject({
      topicId: 0,
      content: 'Quote body',
      contentType: 2,
      quoteTopicId: 88,
    })
  })
})
