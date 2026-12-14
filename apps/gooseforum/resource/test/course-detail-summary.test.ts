// @vitest-environment happy-dom
import { flushPromises, shallowMount } from '@vue/test-utils'
import { expect, test, vi } from 'vitest'
import type { LayoutPayload } from '@gooseforum/client'
import { i18n } from '../src/runtime/i18n'
import { getCourseSummary } from '../src/runtime/api'
import CourseDetailPage from '../src/site/pages/CourseDetailPage.vue'

vi.mock('../src/runtime/api', () => ({
  listCourseReviews: vi.fn(async () => ({ list: [], total: 0 })),
  getCourseRelated: vi.fn(async () => ({ teacherOtherCourses: [], sameCourseOtherTeachers: [] })),
  getCourseSummary: vi.fn(async () => ({ status: 'none' })),
}))

test('opening course details checks the summary once without generating it', async () => {
  const wrapper = shallowMount(CourseDetailPage, {
    props: {
      layout: { viewer: { isAuthenticated: false } } as LayoutPayload,
      props: { course: { id: 93, primaryCode: 'T93', name: '合成课程', department: '测试', creditX10: 20 } },
    },
    global: {
      plugins: [i18n],
      stubs: { AISummaryCard: false, teleport: false },
      directives: { 'code-highlight': {}, 'math-render': {}, 'content-enhancements': {} },
    },
  })
  try {
    await flushPromises()
    expect(vi.mocked(getCourseSummary).mock.calls).toEqual([[93, false, true]])
  } finally {
    wrapper.unmount()
  }
})
