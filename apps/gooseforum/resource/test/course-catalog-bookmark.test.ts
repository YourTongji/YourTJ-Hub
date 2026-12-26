// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import type { CourseCatalogPageProps, CourseSummaryPayload, LayoutPayload } from '@gooseforum/client'
import { i18n, setLocale } from '@/runtime/i18n'
import CourseCatalogPage from '@/site/pages/CourseCatalogPage.vue'
import { bookmarkCourse } from '@/runtime/api'
import { useFlashMessages } from '@/runtime/flash-message'
import { feedAccount, resetFeedAccount } from '@/runtime/feed-telemetry'

vi.mock('@/runtime/api', async importOriginal => ({
  ...await importOriginal<typeof import('@/runtime/api')>(),
  bookmarkCourse: vi.fn(),
  getCourseRelated: vi.fn(async () => ({ teacherOtherCourses: [], sameCourseOtherTeachers: [] })),
  listCourseReviews: vi.fn(async () => ({ list: [], total: 0 })),
  getCourseSummary: vi.fn(async () => ({ status: 'disabled' })),
}))

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (error: unknown) => void
  const promise = new Promise<T>((r, j) => { resolve = r; reject = j })
  return { promise, resolve, reject }
}

function course(id: number, name: string): CourseSummaryPayload {
  return { id, name, primaryCode: `CS${id}`, department: '软件学院', creditX10: 30, teacherName: '老师' }
}

const viewer = { id: 9, username: 'student', isAuthenticated: true }
function catalogProps(ids: number[] = []): CourseCatalogPageProps {
  return {
    query: { page: 1, size: 20 },
    courses: [course(101, '课程A'), course(102, '课程B')],
    departments: [], terms: [], campuses: [],
    pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' },
    bookmarkedCourseIDs: ids,
  }
}

function mountCatalog(ids: number[] = []) {
  return mount(CourseCatalogPage, {
    props: {
      layout: { viewer } as LayoutPayload,
      pageUrl: '/courses',
      props: catalogProps(ids),
    },
    global: { plugins: [i18n], directives: { 'content-enhancements': {} } },
    attachTo: document.body,
  })
}
type Catalog = ReturnType<typeof mountCatalog>

function row(wrapper: Catalog, name: string) {
  return wrapper.get(`[role="button"][aria-label="${name}"]`)
}
function rowBookmark(wrapper: Catalog, name: string) {
  return row(wrapper, name).get('button[data-test="course-bookmark"]')
}
function previewBookmark(wrapper: Catalog) {
  const panel = wrapper.get('aside[role="complementary"]')
  // The panel also has a pin toggle with aria-pressed. Match only the
  // course bookmark control, and require the browser test's selector to be unique.
  expect(panel.findAll('button[aria-pressed]')).toHaveLength(2)
  expect(panel.findAll('button[data-test="course-bookmark"]')).toHaveLength(1)
  return panel.get('button[data-test="course-bookmark"]')
}

beforeEach(async () => {
  await setLocale('zh')
  vi.spyOn(window, 'matchMedia').mockReturnValue({
    matches: false, media: '(max-width: 1023.98px)',
    addEventListener() {}, removeEventListener() {},
  } as unknown as MediaQueryList)
})
afterEach(() => {
  for (const { id } of useFlashMessages().messages.value) useFlashMessages().dismiss(id)
  vi.restoreAllMocks()
  vi.mocked(bookmarkCourse).mockReset()
  document.body.innerHTML = ''
  document.body.style.overflow = ''
})

describe('课程目录及预览收藏回执', () => {
  it('收藏 A 后切换到 B，迟到的 A 回执不能改变 B 的收藏状态', async () => {
    const pending = deferred<boolean>()
    vi.mocked(bookmarkCourse).mockReturnValueOnce(pending.promise)
    const wrapper = mountCatalog()
    try {
      await row(wrapper, '课程A').trigger('click')
      await flushPromises()
      await previewBookmark(wrapper).trigger('click')
      expect(bookmarkCourse).toHaveBeenCalledExactlyOnceWith(101, 1)
      await row(wrapper, '课程B').trigger('click')
      await flushPromises()
      expect(wrapper.get('aside').attributes('aria-label')).toBe('课程B')
      pending.resolve(true)
      await flushPromises()
      expect(rowBookmark(wrapper, '课程B').attributes('aria-pressed')).toBe('false')
      expect(rowBookmark(wrapper, '课程A').attributes('aria-pressed')).toBe('true')
      expect(previewBookmark(wrapper).text()).toBe('收藏课程')
    } finally { wrapper.unmount() }
  })

  it('预览与列表对同一课程的在途收藏不能重复提交', async () => {
    const pending = deferred<boolean>()
    vi.mocked(bookmarkCourse).mockReturnValue(pending.promise)
    const wrapper = mountCatalog()
    try {
      await row(wrapper, '课程A').trigger('click')
      await flushPromises()
      await previewBookmark(wrapper).trigger('click')
      await rowBookmark(wrapper, '课程A').trigger('click')
      await flushPromises()
      expect(bookmarkCourse).toHaveBeenCalledExactlyOnceWith(101, 1)
      pending.resolve(true)
      await flushPromises()
      expect(rowBookmark(wrapper, '课程A').attributes('aria-pressed')).toBe('true')
    } finally { wrapper.unmount() }
  })
  it('取消收藏后退出预览，列表仍保留原课程的正确状态', async () => {
    const pending = deferred<boolean>()
    vi.mocked(bookmarkCourse).mockReturnValueOnce(pending.promise)
    const wrapper = mountCatalog([101, 102])
    try {
      await row(wrapper, '课程A').trigger('click')
      await flushPromises()
      expect(previewBookmark(wrapper).text()).toBe('已收藏')
      await previewBookmark(wrapper).trigger('click')
      expect(bookmarkCourse).toHaveBeenCalledExactlyOnceWith(101, 2)
      await wrapper.get('aside').get('button[aria-label="退出预览"]').trigger('click')
      pending.resolve(true)
      await flushPromises()
      expect(wrapper.find('aside').exists()).toBe(false)
      expect(rowBookmark(wrapper, '课程A').attributes('aria-pressed')).toBe('false')
      expect(rowBookmark(wrapper, '课程B').attributes('aria-pressed')).toBe('true')
    } finally { wrapper.unmount() }
  })

  it('不同课程可独立操作，失败只回滚原课程并允许再次提交', async () => {
    const first = deferred<boolean>()
    const second = deferred<boolean>()
    vi.mocked(bookmarkCourse)
      .mockReturnValueOnce(first.promise)
      .mockReturnValueOnce(second.promise)
      .mockResolvedValueOnce(true)
    const wrapper = mountCatalog([101])
    try {
      await row(wrapper, '课程A').trigger('click')
      await flushPromises()
      await previewBookmark(wrapper).trigger('click')
      expect(rowBookmark(wrapper, '课程A').attributes('aria-pressed')).toBe('false')
      expect(rowBookmark(wrapper, '课程A').attributes('disabled')).toBeDefined()
      await row(wrapper, '课程B').trigger('click')
      await flushPromises()
      expect(previewBookmark(wrapper).attributes('disabled')).toBeUndefined()
      await previewBookmark(wrapper).trigger('click')
      expect(bookmarkCourse).toHaveBeenNthCalledWith(1, 101, 2)
      expect(bookmarkCourse).toHaveBeenNthCalledWith(2, 102, 1)
      second.resolve(true)
      first.reject(new Error('offline'))
      await flushPromises()
      expect(rowBookmark(wrapper, '课程A').attributes('aria-pressed')).toBe('true')
      expect(rowBookmark(wrapper, '课程B').attributes('aria-pressed')).toBe('true')
      expect(rowBookmark(wrapper, '课程A').attributes('disabled')).toBeUndefined()
      expect(useFlashMessages().messages.value.some(message => message.type === 'error')).toBe(true)
      await rowBookmark(wrapper, '课程A').trigger('click')
      await flushPromises()
      expect(bookmarkCourse).toHaveBeenNthCalledWith(3, 101, 2)
      expect(rowBookmark(wrapper, '课程A').attributes('aria-pressed')).toBe('false')
      expect(rowBookmark(wrapper, '课程B').attributes('aria-pressed')).toBe('true')
    } finally { wrapper.unmount() }
  })

  it('旧账号写入失败不回滚新账号同课程，也不解除新请求占用', async () => {
    const original = feedAccount()
    resetFeedAccount(9)
    const old = deferred<boolean>()
    const next = deferred<boolean>()
    vi.mocked(bookmarkCourse).mockReturnValueOnce(old.promise).mockReturnValueOnce(next.promise)
    const wrapper = mountCatalog([101])
    try {
      await rowBookmark(wrapper, '课程A').trigger('click')
      expect(bookmarkCourse).toHaveBeenNthCalledWith(1, 101, 2)
      resetFeedAccount(10)
      await wrapper.setProps({
        layout: { viewer: { ...viewer, id: 10 } } as LayoutPayload,
        props: catalogProps([101, 102]),
      })
      expect(rowBookmark(wrapper, '课程A').attributes('aria-pressed')).toBe('true')
      expect(rowBookmark(wrapper, '课程B').attributes('aria-pressed')).toBe('true')
      await rowBookmark(wrapper, '课程A').trigger('click')
      expect(bookmarkCourse).toHaveBeenNthCalledWith(2, 101, 2)
      old.reject(new Error('old account failed'))
      await flushPromises()
      expect(rowBookmark(wrapper, '课程A').attributes('aria-pressed')).toBe('false')
      expect(rowBookmark(wrapper, '课程A').attributes('disabled')).toBeDefined()
      expect(useFlashMessages().messages.value.some(message => message.type === 'error')).toBe(false)
      next.resolve(true)
      await flushPromises()
      expect(rowBookmark(wrapper, '课程A').attributes('disabled')).toBeUndefined()
      expect(rowBookmark(wrapper, '课程B').attributes('aria-pressed')).toBe('true')
    } finally { wrapper.unmount(); resetFeedAccount(original) }
  })

  it.each(['success', 'failure'])('目录卸载后的旧 %s 回执不影响重新挂载的目录或全局提示', async outcome => {
    const old = deferred<boolean>()
    const next = deferred<boolean>()
    vi.mocked(bookmarkCourse).mockReturnValueOnce(old.promise).mockReturnValueOnce(next.promise)
    const original = mountCatalog()
    let remounted: Catalog | undefined
    let originalUnmounted = false
    try {
      await rowBookmark(original, '课程A').trigger('click')
      expect(bookmarkCourse).toHaveBeenNthCalledWith(1, 101, 1)
      original.unmount()
      originalUnmounted = true
      remounted = mountCatalog([102])
      await rowBookmark(remounted, '课程A').trigger('click')
      expect(bookmarkCourse).toHaveBeenNthCalledWith(2, 101, 1)
      if (outcome === 'success') old.resolve(true)
      else old.reject(new Error('old page failed'))
      await flushPromises()
      expect(rowBookmark(remounted, '课程A').attributes('aria-pressed')).toBe('true')
      expect(rowBookmark(remounted, '课程A').attributes('disabled')).toBeDefined()
      expect(rowBookmark(remounted, '课程B').attributes('aria-pressed')).toBe('true')
      expect(useFlashMessages().messages.value.some(message => message.type === 'error')).toBe(false)
      next.resolve(true)
      await flushPromises()
      expect(rowBookmark(remounted, '课程A').attributes('disabled')).toBeUndefined()
    } finally {
      if (!originalUnmounted) original.unmount()
      remounted?.unmount()
    }
  })

})
