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

test('仅有搜索词时仍显示无筛选，选中条件后只显示对应标签', async () => {
  const wrapper = mountCatalog({ keyword: '普通物理' })
  try {
    const bar = wrapper.get('[aria-controls="course-more-filters"]').element.parentElement!
    expect(bar.textContent).toContain('无筛选')
    expect(bar.querySelector('a')).toBeNull()
    const props = wrapper.props('props')
    await wrapper.setProps({ props: { ...props, query: { ...props.query, campus: ['嘉定'] } } })
    expect(bar.textContent).not.toContain('无筛选')
    expect(bar.textContent).toContain('嘉定')
  } finally {
    wrapper.unmount()
  }
})

test('更多筛选与快捷筛选都保留搜索框当前的课程名', async () => {
  const wrapper = mountCatalog({ keyword: '普通物理' })
  try {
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

test('重新搜索课名时保留已应用的多选条件和排序，不带入旧页码', async () => {
  const wrapper = mountCatalog({
    keyword: '物理', department: ['物理科学与工程学院'], term: ['2025-1', '2025-2'],
    campus: ['四平路', '嘉定'], instructor: ['张老师'], onlyWithReviews: true, sortBy: 'rating', page: 3,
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
    expect(data.get('sortBy')).toBe('rating')
    expect(data.has('page')).toBe(false)
  } finally {
    wrapper.unmount()
  }
})

test('筛选面板和空结果页清除全部筛选时保留当前课名和表头排序', async () => {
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
    await wrapper.setProps({ props: { ...props, query: { keyword: '普通物理', page: 1, size: 20 } } })
    expect(clearLinks()).toHaveLength(0)
  } finally {
    wrapper.unmount()
  }
})

test('再次点击常用筛选时只取消该项，保留课名、其他学期和筛选', async () => {
  const wrapper = mountCatalog({ keyword: '物理', campus: ['嘉定'], term: ['上学期'] })
  try {
    const props = wrapper.props('props')
    const terms = [{ value: '当前', label: '本学期' }]
    await wrapper.setProps({ props: { ...props, terms } })
    const params = (name: string, active: boolean) => {
      const link = wrapper.findAll('[role="group"] a').find(item => item.text() === name)!
      expect(link.attributes('aria-current')).toBe(active ? 'true' : undefined)
      const search = new URL(link.attributes('href'), 'https://example.com').searchParams
      expect(search.get('keyword')).toBe('物理')
      expect(search.get('campus')).toBe('嘉定')
      return search
    }
    expect(params('高评分', false).get('sortBy')).toBe('rating')
    expect(params('有评价', false).get('onlyWithReviews')).toBe('1')
    expect(params('本学期', false).getAll('term')).toEqual(['上学期', '当前'])

    const query = { ...props.query, sortBy: 'rating', onlyWithReviews: true, term: ['上学期', '当前'] }
    await wrapper.setProps({ props: { ...props, terms, query } })
    const rating = params('高评分', true)
    expect(rating.has('sortBy')).toBe(false)
    expect(rating.get('onlyWithReviews')).toBe('1')
    const reviews = params('有评价', true)
    expect(reviews.has('onlyWithReviews')).toBe(false)
    expect(reviews.get('sortBy')).toBe('rating')
    expect(params('本学期', true).getAll('term')).toEqual(['上学期'])
  } finally {
    wrapper.unmount()
  }
})

test('表头在降序、升序和默认间切换，保留查询并和高评分快捷入口同步', async () => {
  const wrapper = mountCatalog({ keyword: '物理', campus: ['嘉定'], onlyWithReviews: true, page: 3 })
  try {
    const props = wrapper.props('props')
    const courses = [{ id: 1, name: '物理', primaryCode: 'A', department: '物理学院', creditX10: 20 }]
    await wrapper.get('[aria-controls="course-more-filters"]').trigger('click')
    const form = wrapper.get<HTMLFormElement>('#course-more-filters').element
    expect(form.textContent).not.toContain('按评分排序')
    expect(form.textContent).not.toContain('默认排序')
    for (const [sortBy, ratingNext, countNext, direction] of [
      ['', 'rating', 'reviewCount', 'none'],
      ['rating', 'ratingAsc', 'reviewCount', 'descending'],
      ['ratingAsc', '', 'reviewCount', 'ascending'],
      ['reviewCount', 'rating', 'reviewCountAsc', 'descending'],
      ['reviewCountAsc', 'rating', '', 'ascending'],
    ]) {
      await wrapper.setProps({ pageUrl: '/courses?sortBy=' + sortBy, props: { ...props, courses, query: { ...props.query, sortBy } } })
      const headers = wrapper.findAll('th').filter(th => th.find('a').exists())
      expect(headers.map(th => th.text())).toEqual(['评分', '评价数'])
      for (const [i, name] of ['rating', 'reviewCount'].entries()) {
        const header = headers[i]
        expect(header.attributes('aria-sort') ?? 'none').toBe(sortBy.startsWith(name) ? direction : 'none')
        const params = new URL(header.get('a').attributes('href'), 'https://example.com').searchParams
        expect(params.get('sortBy') ?? '').toBe(i === 0 ? ratingNext : countNext)
        expect(params.get('keyword')).toBe('物理')
        expect(params.get('campus')).toBe('嘉定')
        expect(params.get('onlyWithReviews')).toBe('1')
        expect(params.has('page')).toBe(false)
      }
      const high = wrapper.findAll('[role="group"] a').find(a => a.text() === '高评分')!
      expect(high.attributes('aria-current')).toBe(sortBy === 'rating' ? 'true' : undefined)
      expect(new FormData(form).get('sortBy') ?? '').toBe(sortBy)
      const search = wrapper.get<HTMLInputElement>('#course-keyword').element.form!
      expect(new FormData(search).getAll('sortBy')).toEqual(sortBy ? [sortBy] : [])
    }
  } finally {
    wrapper.unmount()
  }
})

test('重新渲染时保留教师姓名草稿，切换查询时回填已提交的姓名', async () => {
  const wrapper = mountCatalog({ instructor: ['方寅'] })
  try {
    await wrapper.get('[aria-controls="course-more-filters"]').trigger('click')
    const teacher = wrapper.get<HTMLInputElement>('#course-instructor')
    for (const name of ['方', '', '许静平']) {
      await teacher.setValue(name)
      await wrapper.get('#course-keyword').setValue('物理' + name)
      expect(teacher.element.value).toBe(name)
      expect(new FormData(teacher.element.form!).get('instructor')).toBe(name)
    }
    const props = wrapper.props('props')
    await wrapper.setProps({
      pageUrl: '/courses?instructor=叶海',
      props: { ...props, query: { ...props.query, instructor: ['叶海'] } },
    })
    expect(teacher.element.value).toBe('叶海')
  } finally {
    wrapper.unmount()
  }
})
