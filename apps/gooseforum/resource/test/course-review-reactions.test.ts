// @vitest-environment happy-dom
import { flushPromises, shallowMount } from '@vue/test-utils'
import { afterEach, beforeEach, expect, test, vi } from 'vitest'
import type { LayoutPayload } from '@gooseforum/client'
import { i18n } from '../src/runtime/i18n'
import { listCourseReviews, setReviewHelpful, setReviewDislike, type ReviewPayload } from '../src/runtime/api'
import CourseDetailPage from '../src/site/pages/CourseDetailPage.vue'

vi.mock('../src/runtime/api', () => ({
  listCourseReviews: vi.fn(),
  getCourseRelated: vi.fn(async () => ({ teacherOtherCourses: [], sameCourseOtherTeachers: [] })),
  setReviewHelpful: vi.fn(),
  setReviewDislike: vi.fn(),
}))
vi.mock('../src/runtime/flash-message', () => ({ useFlashMessages: () => ({ push: vi.fn() }) }))

function deferred() {
  let resolve!: (value: boolean) => void
  let reject!: (error: Error) => void
  const promise = new Promise<boolean>((yes, no) => { resolve = yes; reject = no })
  return { promise, resolve, reject }
}

function review(id: number): ReviewPayload {
  return {
    id, offeringId: 902, rating: 4, content: '合成评价', contentHtml: '<p>合成评价</p>',
    author: { kind: 'member', label: '测试用户' },
    viewer: { canEdit: false, canDelete: false, isHelpful: false, isDisliked: false },
    helpfulCount: 3, dislikeCount: 2, createdAt: '2026-10-01T00:00:00Z', updatedAt: '2026-10-01T00:00:00Z',
  }
}

async function mountPage() {
  vi.mocked(listCourseReviews).mockResolvedValue({ list: [review(1), review(2)], total: 2 })
  const wrapper = shallowMount(CourseDetailPage, {
    props: {
      layout: { viewer: { id: 42, isAuthenticated: true } } as LayoutPayload,
      props: { course: { id: 93, primaryCode: 'T93', name: '合成课程', department: '测试', creditX10: 20, offerings: [{ id: 902, termCode: '2026-2027-1', classCode: '02' }] } },
    },
    global: {
      plugins: [i18n],
      stubs: { TwemojiText: false },
      directives: { 'code-highlight': {}, 'math-render': {}, 'content-enhancements': {} },
    },
  })
  await flushPromises()
  const reactions = (id: number) => {
    const buttons = wrapper.get('#course-review-' + id).findAll('button[aria-pressed]')
    expect(buttons).toHaveLength(2)
    return buttons
  }
  return { wrapper, reactions }
}

beforeEach(() => {
  vi.clearAllMocks()
  vi.mocked(setReviewHelpful).mockResolvedValue(true)
  vi.mocked(setReviewDislike).mockResolvedValue(true)
})
afterEach(() => vi.restoreAllMocks())

test('同一评价有用请求在途时，两种互斥操作共享占用，其他评价仍可独立操作', async () => {
  const first = deferred()
  vi.mocked(setReviewHelpful).mockReturnValueOnce(first.promise)
  const { wrapper, reactions } = await mountPage()
  try {
    await reactions(1)[0].trigger('click')
    expect(setReviewHelpful).toHaveBeenCalledWith(1, true)
    // Server applies each request transactionally; a competing opposite request must not be sent.
    await reactions(1)[1].trigger('click')
    expect(setReviewDislike).not.toHaveBeenCalled()
    expect(reactions(1).map(b => (b.element as HTMLButtonElement).disabled)).toEqual([true, true])
    await reactions(2)[1].trigger('click')
    await flushPromises()
    expect(setReviewDislike).toHaveBeenCalledWith(2, true)
    expect(reactions(2)[1].attributes('aria-pressed')).toBe('true')
    first.resolve(true)
    await flushPromises()
    expect(reactions(1).map(b => b.attributes('aria-pressed'))).toEqual(['true', 'false'])
    expect(reactions(1).map(b => (b.element as HTMLButtonElement).disabled)).toEqual([false, false])
    await reactions(1)[1].trigger('click')
    await flushPromises()
    expect(setReviewDislike).toHaveBeenCalledWith(1, true)
    expect(reactions(1).map(b => b.attributes('aria-pressed'))).toEqual(['false', 'true'])
    expect(reactions(1).map(b => b.get('span.tabular-nums').element.textContent)).toEqual(['3','3'])
  } finally {
    first.resolve(true)
    wrapper.unmount()
  }
})

test('无用失败后释放同一评价两种操作，原状态不变且可以重试', async () => {
  const first = deferred()
  vi.mocked(setReviewDislike).mockReturnValueOnce(first.promise)
  const { wrapper, reactions } = await mountPage()
  try {
    await reactions(1)[1].trigger('click')
    expect(reactions(1).map(b => (b.element as HTMLButtonElement).disabled)).toEqual([true, true])
    await reactions(1)[0].trigger('click')
    expect(setReviewHelpful).not.toHaveBeenCalled()
    first.reject(new Error('合成失败'))
    await flushPromises()
    expect(reactions(1).map(b => b.attributes('aria-pressed'))).toEqual(['false','false'])
    expect(reactions(1).map(b => b.get('span.tabular-nums').element.textContent)).toEqual(['3','2'])
    expect(reactions(1).map(b => (b.element as HTMLButtonElement).disabled)).toEqual([false,false])
    await reactions(1)[1].trigger('click')
    await flushPromises()
    expect(setReviewDislike).toHaveBeenCalledTimes(2)
    expect(reactions(1)[1].attributes('aria-pressed')).toBe('true')
  } finally {
    first.resolve(true)
    wrapper.unmount()
  }
})
