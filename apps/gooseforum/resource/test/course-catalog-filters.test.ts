// @vitest-environment happy-dom
import { shallowMount } from '@vue/test-utils'
import { beforeAll, expect, test } from 'vitest'
import type { CourseCatalogPageProps, LayoutPayload } from '@gooseforum/client'
import { i18n, setLocale } from '@/runtime/i18n'
import CourseCatalogPage from '@/site/pages/CourseCatalogPage.vue'

beforeAll(async () => {
  await setLocale('zh')
})

function mountCatalog(query: Partial<CourseCatalogPageProps['query']>) {
  return shallowMount(CourseCatalogPage, {
    props: {
      layout: { viewer: { isAuthenticated: false } } as LayoutPayload,
      pageUrl: '/courses',
      props: {
        query: { page: 1, size: 20, ...query },
        courses: [], departments: [], terms: [], campuses: [],
        pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' },
      },
    },
    global: { plugins: [i18n], stubs: { TwemojiText: false, EmptyState: false } },
  })
}

test('更多筛选与快捷筛选都保留搜索框当前的课程名', async () => {
  const wrapper = mountCatalog({ keyword: '普通物理' })
  try {
    expect(wrapper.find('[aria-controls="course-more-filters"]').exists()).toBe(false)
    await wrapper.findAll('button').find(b => b.text() === '按课号浏览与筛选')!.trigger('click')
    await wrapper.get('[aria-controls="course-more-filters"]').trigger('click')
    const form = wrapper.get<HTMLFormElement>('#course-more-filters').element
    expect(new FormData(form).getAll('keyword')).toEqual(['普通物理'])
    await wrapper.get('#course-keyword').setValue('高等数学')
    expect(new FormData(form).getAll('keyword')).toEqual(['高等数学'])
    const href = wrapper.get('a[href*="onlyWithReviews=1"]').attributes('href')
    expect(new URL(href, 'https://example.com').searchParams.get('keyword')).toBe('高等数学')
    await wrapper.get('#course-keyword').setValue('')
    expect(new FormData(form).has('keyword')).toBe(false)
  } finally {
    wrapper.unmount()
  }
})

test.each(['rating', 'reviewCount'])('重新搜索课名时保留已应用的多选条件和排序 %s，不带入旧页码', async (sortBy) => {
  const wrapper = mountCatalog({
    keyword: '物理', department: ['物理科学与工程学院'], term: ['2025-1', '2025-2'],
    campus: ['四平路', '嘉定'], instructor: ['张老师'], onlyWithReviews: true, sortBy, page: 3,
  })
  try {
    const input = wrapper.get<HTMLInputElement>('#course-keyword')
    await input.setValue('普通物理')
    const data = new FormData(input.element.form!)
    expect(data.getAll('keyword')).toEqual(['普通物理'])
    expect(data.getAll('department')).toEqual(['物理科学与工程学院'])
    expect(data.getAll('term')).toEqual(['2025-1', '2025-2'])
    expect(data.getAll('campus')).toEqual(['四平路', '嘉定'])
    expect(data.getAll('instructor')).toEqual(['张老师'])
    expect(data.get('onlyWithReviews')).toBe('1')
    expect(data.getAll('sortBy')).toEqual([sortBy])
    expect(data.has('page')).toBe(false)
  } finally {
    wrapper.unmount()
  }
})

test('筛选面板和空结果页清除全部筛选时保留当前课名和已应用的排序', async () => {
  const wrapper = mountCatalog({ keyword: '普通物理', campus: ['嘉定'], sortBy: 'rating', page: 3 })
  try {
    await wrapper.get('[aria-controls="course-more-filters"]').trigger('click')
    const clearLinks = () => wrapper.findAll('a').filter(link => link.text().includes('清除全部筛选'))
    const hrefs = () => clearLinks().map(link => link.attributes('href'))
    for (const keyword of ['普通物理', '数学 & 物理', '']) {
      await wrapper.get('#course-keyword').setValue(keyword)
      const expected = '/courses?' + new URLSearchParams({ ...(keyword && { keyword }), sortBy: 'rating' })
      expect(hrefs()).toEqual([expected, expected])
    }
    const props = wrapper.props('props')
    await wrapper.setProps({ props: { ...props, query: { keyword: '普通物理', sortBy: 'rating', page: 1, size: 20 } } })
    expect(clearLinks()).toHaveLength(0)
  } finally {
    wrapper.unmount()
  }
})

test('点击全部院系只取消院系限制，保留课名和其他条件并恢复高亮', async () => {
  const wrapper = mountCatalog({ keyword: '物理', department: ['物理科学与工程学院'], term: ['2025-1'], page: 3 })
  try {
    const all = wrapper.findAll('a').find(link => link.text() === '全部院系')!
    expect(all.classes()).not.toContain('bg-primary')
    const params = new URL(all.attributes('href'), 'https://example.com').searchParams
    expect([...params]).toEqual([['keyword', '物理'], ['term', '2025-1']])
    const props = wrapper.props('props')
    await wrapper.setProps({ props: { ...props, query: { ...props.query, department: [], page: 1 } } })
    expect(all.classes()).toContain('bg-primary')
  } finally {
    wrapper.unmount()
  }
})
