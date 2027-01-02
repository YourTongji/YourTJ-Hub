// @vitest-environment happy-dom
import { mount, flushPromises } from '@vue/test-utils'
import { beforeAll, beforeEach, expect, test, vi } from 'vitest'
import { i18n, setLocale } from '@/runtime/i18n'
import AcademyCompare from '@/site/components/AcademyCompare.vue'
import fixture from '../../../../packages/api-contract/fixtures/academy-courses.json'

const api = vi.hoisted(() => ({ listAcademyCourses: vi.fn(), listAcademyReviews: vi.fn() }))
vi.mock('@/runtime/api', () => api)

beforeAll(() => setLocale('zh'))
beforeEach(() => {
  vi.resetAllMocks()
  api.listAcademyCourses.mockResolvedValue(fixture.result)
  api.listAcademyReviews.mockResolvedValue({ total: 0, list: [] })
})
const mountCompare = () => mount(AcademyCompare, {
  props: { keyword: '编程' },
  global: { plugins: [i18n] },
})

test('compare a teacher, open one class and discard late private responses on a new search', async () => {
  const wrapper = mountCompare()
  try {
    await flushPromises()
    await wrapper.get('article button').trigger('click')
    await flushPromises()
    expect(api.listAcademyCourses).toHaveBeenLastCalledWith(expect.objectContaining({ courseId: 1 }))
    expect(wrapper.text()).toContain('4.0')
    expect(wrapper.get('details').text()).toContain('001')
    const choice = wrapper.findAll('button').find((b) => b.text() === '李明')
    await choice!.trigger('click')
    await flushPromises()
    expect(api.listAcademyReviews).toHaveBeenLastCalledWith(expect.objectContaining({ courseId: 1, scope: 'teacher', teacherId: 1 }))
    let release!: (value: unknown) => void
    api.listAcademyReviews.mockImplementationOnce(() => new Promise((resolve) => { release = resolve }))
    await wrapper.get('details button').trigger('click')
    expect(api.listAcademyReviews).toHaveBeenLastCalledWith(expect.objectContaining({ scope: 'section', sectionId: 1 }))
    api.listAcademyCourses.mockResolvedValueOnce({ ...fixture.result, total: 0, items: [] })
    await wrapper.setProps({ keyword: '新课程' })
    release({ total: 1, list: [{ id: 2, author: { label: '匿名' }, content: '过期', createdAt: '2026-01-01' }] })
    await flushPromises()
    expect(wrapper.find('article').exists()).toBe(false)
    expect(wrapper.text()).not.toContain('过期')
  } finally { wrapper.unmount() }
})

test('failed catalog read exposes retry and history reissues the query', async () => {
  api.listAcademyCourses.mockRejectedValueOnce(new Error('offline'))
  const wrapper = mountCompare()
  try {
    await flushPromises()
    expect(wrapper.get('[role="alert"]').text()).toContain('offline')
    await wrapper.get('[role="alert"] button').trigger('click')
    await flushPromises()
    expect(wrapper.text()).toContain('编程')
    await wrapper.get('input[type=checkbox]').setValue(true)
    expect(api.listAcademyCourses).toHaveBeenLastCalledWith(expect.objectContaining({ history: true, keyword: '编程' }))
  } finally { wrapper.unmount() }
})

test('a card lookup leaves the audience open and displays the graduate roster', async () => {
  api.listAcademyCourses.mockResolvedValueOnce({ ...fixture.result, items: [{ ...fixture.result.items[0], audience: 'graduate' }] })
  const wrapper = mount(AcademyCompare, { props: { cardId: 1 }, global: { plugins: [i18n] } })
  try {
    await flushPromises()
    expect(api.listAcademyCourses.mock.calls.at(-1)?.[0].audience).toBeUndefined()
    expect(wrapper.get('select').element.value).toBe('graduate')
    expect(wrapper.get('details').text()).toContain('001')
  } finally { wrapper.unmount() }
})
