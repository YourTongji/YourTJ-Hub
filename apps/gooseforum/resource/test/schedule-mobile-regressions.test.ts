// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, test } from 'vitest'
import { flushPromises, mount, type VueWrapper } from '@vue/test-utils'

import { i18n } from '../src/runtime/i18n'
import ScheduleRoughList from '../src/site/components/schedule/ScheduleRoughList.vue'
import { useScheduleStore } from '../src/site/composables/useScheduleStore'
import type { PkStagedCourse } from '../src/site/types/pk'

function makeCourse(code: string): PkStagedCourse {
  return {
    courseCode: code,
    courseName: code,
    courseNameReserved: `课程${code}`,
    credit: 2,
    courseType: '选',
    teacher: [],
    status: 0,
    courseDetail: [],
  }
}

describe('Schedule 移动端回归', () => {
  let wrapper: VueWrapper | null = null

  beforeEach(() => {
    localStorage.clear()
    const store = useScheduleStore()
    store.clearStagedAndSelectedCourses()
    store.pushStagedCourse(makeCourse('M001'))
  })

  afterEach(() => {
    wrapper?.unmount()
    wrapper = null
    document.body.innerHTML = ''
  })

  test('移动端候选课程列表交给页面原生纵向滚动，桌面容器内才启用内部滚动，点按课程仍可打开', async () => {
    wrapper = mount(ScheduleRoughList, { global: { plugins: [i18n] } })
    await flushPromises()

    // 内部滚动只在页面的 schedule 容器（桌面/平板布局）内生效；移动端 tab 不在该容器内。
    const list = wrapper.get('ul')
    expect(list.classes()).toContain('@min-[66rem]/schedule:overflow-y-auto')
    expect(list.classes()).toContain('@max-[66rem]/schedule:overflow-y-auto')
    expect(list.classes()).toContain('@min-[66rem]/schedule:overscroll-contain')
    expect(list.classes()).not.toContain('overflow-y-auto')
    expect(list.classes()).not.toContain('overscroll-contain')

    await wrapper.get('li button.group').trigger('click')
    expect(wrapper.emitted('openDetail')).toHaveLength(1)
  })

  test('专业课识别说明常驻可见，链接直达高级检索；研究生不显示', async () => {
    wrapper = mount(ScheduleRoughList, { global: { plugins: [i18n] } })
    await flushPromises()

    const note = wrapper.get('[data-testid="schedule-academic-info"]')
    expect(note.text()).toContain(i18n.global.t('schedule.academicInfoNotice'))
    await note.get('button').trigger('click')
    expect(wrapper.emitted('openPicker')).toEqual([['search']])

    useScheduleStore().setAudience('graduate')
    await flushPromises()
    expect(wrapper.find('[data-testid="schedule-academic-info"]').exists()).toBe(false)
    useScheduleStore().setAudience('undergraduate')
  })
})
