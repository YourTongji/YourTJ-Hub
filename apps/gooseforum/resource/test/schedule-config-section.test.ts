// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, test, vi } from 'vitest'
import { flushPromises, mount, type VueWrapper } from '@vue/test-utils'

import { i18n } from '../src/runtime/i18n'

const getPkCalendars = vi.fn()
const getPkGrades = vi.fn()
const getPkMajors = vi.fn()
vi.mock('../src/runtime/pk-api', () => ({
  getPkCalendars: () => getPkCalendars(),
  getPkGrades: (calendarId: number) => getPkGrades(calendarId),
  getPkMajors: (grade: number, calendarId: number) => getPkMajors(grade, calendarId),
}))

import ScheduleConfigSection from '../src/site/components/schedule/ScheduleConfigSection.vue'
import { useScheduleStore } from '../src/site/composables/useScheduleStore'

function mountConfig() {
  return mount(ScheduleConfigSection, { attachTo: document.body, global: { plugins: [i18n] } })
}

describe('ScheduleConfigSection 折叠/展开交互与状态持久化', () => {
  let mounted: VueWrapper | null = null

  beforeEach(() => {
    vi.resetAllMocks()
    localStorage.clear()
    const store = useScheduleStore()
    store.setConfigCollapsed(false)
    store.state.majorSelected = {
      calendarId: 121,
      grade: 2024,
      major: '080901',
      majorName: '计算机科学与技术',
    }
    store.state.calendars = [
      { calendarId: 121, calendarName: '2025-2026学年第2学期' },
    ]
    getPkCalendars.mockResolvedValue([{ calendarId: 121, calendarName: '2025-2026学年第2学期' }])
    getPkGrades.mockResolvedValue([2024])
    getPkMajors.mockResolvedValue([{ code: '080901', name: '计算机科学与技术' }])
  })

  afterEach(() => {
    mounted?.unmount()
    mounted = null
  })

  test('首次展开加载配置，再次展开保留专业且不重复请求', async () => {
    useScheduleStore().setConfigCollapsed(true)
    mounted = mountConfig()
    await flushPromises()
    expect(getPkCalendars).not.toHaveBeenCalled()

    const toggle = mounted.get('header button')
    await toggle.trigger('click')
    await flushPromises()
    await toggle.trigger('click')
    await toggle.trigger('click')
    expect(mounted.text()).not.toContain(i18n.global.t('schedule.loading'))
    await flushPromises()
    expect(getPkCalendars).toHaveBeenCalledTimes(1)
    expect(getPkGrades).toHaveBeenCalledTimes(1)
    expect(getPkMajors).toHaveBeenCalledTimes(1)
    expect((mounted.get('[data-testid="schedule-major-combobox-input"]').element as HTMLInputElement).value)
      .toContain('计算机科学与技术')
  })

  test('收起时恢复已保存的学期摘要，展开后复用学期并加载年级和专业', async () => {
    const store = useScheduleStore()
    store.setConfigCollapsed(true)
    store.setCalendars([])
    const saved = { ...store.state.majorSelected }
    store.state.majorSelected = { calendarId: undefined, grade: undefined, major: undefined }
    mounted = mountConfig()
    await flushPromises()
    expect(getPkCalendars).not.toHaveBeenCalled()

    // 父页面在子组件挂载后才从本地恢复配置。
    store.state.majorSelected = saved
    await flushPromises()
    expect(mounted.get('[data-testid="schedule-config-collapsed-bar"]').text()).toContain('2025-2026学年第2学期')
    expect(getPkGrades).not.toHaveBeenCalled()
    expect(getPkMajors).not.toHaveBeenCalled()
    expect(store.state.majorSelected).toEqual(saved)

    await mounted.get('header button').trigger('click')
    await flushPromises()
    expect(getPkCalendars).toHaveBeenCalledTimes(1)
    expect(getPkGrades).toHaveBeenCalledWith(121)
    expect(getPkMajors).toHaveBeenCalledWith(2024, 121)
  })

  test('收起时学期列表缺少已存学期也不切换学期或清空方案', async () => {
    const store = useScheduleStore()
    store.setConfigCollapsed(true)
    store.setCalendars([])
    const saved = { ...store.state.majorSelected }
    getPkCalendars.mockResolvedValue([{ calendarId: 122, calendarName: '2026-2027学年第1学期' }])
    mounted = mountConfig()
    await flushPromises()
    expect(getPkCalendars).toHaveBeenCalledTimes(1)
    expect(store.state.majorSelected).toEqual(saved)
    expect(getPkGrades).not.toHaveBeenCalled()
    expect(mounted.get('[data-testid="schedule-config-collapsed-bar"]').text()).not.toContain('2026-2027学年第1学期')
  })

  test('学期加载失败后重新展开可重试', async () => {
    getPkCalendars.mockRejectedValueOnce(new Error('offline'))
    mounted = mountConfig()
    await flushPromises()
    expect(mounted.text()).toContain('offline')
    const toggle = mounted.get('header button')
    await toggle.trigger('click')
    await toggle.trigger('click')
    await flushPromises()
    expect(getPkCalendars).toHaveBeenCalledTimes(2)
    expect(mounted.text()).not.toContain('offline')
    expect(mounted.find('[data-testid="schedule-config-ready-card"]').exists()).toBe(true)
  })

  test('默认状态：未保存收起偏好时，默认呈现展开状态', async () => {
    mounted = mountConfig()
    await flushPromises()

    expect(mounted.find('[data-testid="schedule-config-expanded-wrap"]').isVisible()).toBe(true)
    expect(mounted.find('[data-testid="schedule-config-collapsed-bar"]').exists()).toBe(false)
  })

  test('收起与展开交互：调用 collapse 后显示摘要条，点击摘要条恢复展开', async () => {
    mounted = mountConfig()
    await flushPromises()

    // 触发收起
    const vm = mounted.vm as any
    vm.collapse()
    await flushPromises()

    const collapsedBar = mounted.find('[data-testid="schedule-config-collapsed-bar"]')
    expect(collapsedBar.exists()).toBe(true)
    const store = useScheduleStore()
    const planName = store.state.plans.find((p) => p.id === store.state.activePlanId)?.name || 'Plan 1'
    expect(collapsedBar.text()).toContain(planName)
    expect(collapsedBar.text()).toContain('2025-2026学年第2学期')
    expect(collapsedBar.text()).not.toContain('2024')
    expect(collapsedBar.attributes('title')).toBe(`${planName} · 2025-2026学年第2学期 · 计算机科学与技术`)
    expect(store.state.majorSelected.grade).toBe(2024)
    expect(collapsedBar.text()).toContain('计算机科学与技术')
    expect(localStorage.getItem('goose:scheduleConfigCollapsed')).toBe('1')

    // 点击收起条展开
    await collapsedBar.trigger('click')
    await flushPromises()

    expect(mounted.find('[data-testid="schedule-config-expanded-wrap"]').isVisible()).toBe(true)
    expect(localStorage.getItem('goose:scheduleConfigCollapsed')).toBe('0')
  })

  test('键盘交互：支持 Enter 和 Space 展开', async () => {
    mounted = mountConfig()
    await flushPromises()

    const vm = mounted.vm as any
    vm.collapse()
    await flushPromises()

    const collapsedBar = mounted.find('[data-testid="schedule-config-collapsed-bar"]')
    expect(collapsedBar.exists()).toBe(true)

    // 按 Enter 键展开
    await collapsedBar.trigger('keydown.enter')
    await flushPromises()
    expect(mounted.find('[data-testid="schedule-config-expanded-wrap"]').isVisible()).toBe(true)

    // 再次收起并按 Space 键展开
    vm.collapse()
    await flushPromises()
    const collapsedBar2 = mounted.find('[data-testid="schedule-config-collapsed-bar"]')
    await collapsedBar2.trigger('keydown.space')
    await flushPromises()
    expect(mounted.find('[data-testid="schedule-config-expanded-wrap"]').isVisible()).toBe(true)
  })

  test('持久化记忆：存储为 1 时，挂载自动保持收起状态', async () => {
    localStorage.setItem('goose:scheduleConfigCollapsed', '1')

    mounted = mountConfig()
    await flushPromises()

    expect(mounted.find('[data-testid="schedule-config-collapsed-bar"]').exists()).toBe(true)
    expect(mounted.find('[data-testid="schedule-config-expanded-wrap"]').isVisible()).toBe(false)
  })

  test('持久化记忆：存储为 1 时无论是否已选专业均保持收起记忆，切页面不自动展开', async () => {
    localStorage.setItem('goose:scheduleConfigCollapsed', '1')
    const store = useScheduleStore()
    store.state.majorSelected = {
      calendarId: 121,
      grade: 2024,
      major: undefined,
    }

    mounted = mountConfig()
    await flushPromises()

    expect(mounted.find('[data-testid="schedule-config-collapsed-bar"]').exists()).toBe(true)
    expect(mounted.find('[data-testid="schedule-config-expanded-wrap"]').isVisible()).toBe(false)
  })

  test('切页面仿真：收起配置后切页面（组件卸载重挂载），依然保持收起状态', async () => {
    // 首次进入排课页
    mounted = mountConfig()
    await flushPromises()

    // 用户主动点击收起
    const vm = mounted.vm as any
    vm.collapse()
    await flushPromises()
    expect(mounted.find('[data-testid="schedule-config-collapsed-bar"]').exists()).toBe(true)
    expect(localStorage.getItem('goose:scheduleConfigCollapsed')).toBe('1')

    // 用户切换到其他页面（模拟排课器组件卸载）
    mounted.unmount()
    mounted = null

    // 用户切回排课页面（重新挂载排课器组件）
    mounted = mountConfig()
    await flushPromises()

    // 验证切页面回来后依然严格保持收起记忆，绝不自动展开
    expect(mounted.find('[data-testid="schedule-config-collapsed-bar"]').exists()).toBe(true)
    expect(mounted.find('[data-testid="schedule-config-expanded-wrap"]').isVisible()).toBe(false)
  })

  test.each([false, true])('配置标题栏保留唯一收起入口，专业已选为 %s 时正确显示就绪状态', async (ready) => {
    if (!ready) useScheduleStore().state.majorSelected = { calendarId: 121, grade: 2024 }
    mounted = mountConfig()
    await flushPromises()

    expect(mounted.find(`button[aria-label="${i18n.global.t('schedule.planAdd')}"]`).exists()).toBe(true)
    expect(mounted.find(`button[aria-label="${i18n.global.t('schedule.planMore')}"]`).exists()).toBe(true)
    const collapseButtons = mounted.findAll('button').filter(button =>
      button.attributes('aria-label') === i18n.global.t('schedule.collapseSettings') ||
      button.text() === i18n.global.t('schedule.collapseSettings'),
    )
    expect(collapseButtons).toHaveLength(1)
    const toggle = mounted.get('header button')
    expect(toggle.attributes('aria-expanded')).toBe('true')
    expect(mounted.get('header').text()).toContain(i18n.global.t('schedule.configTitle'))
    expect(mounted.get('header button').element).toBe(collapseButtons[0]!.element)
    expect(toggle.classes()).toContain('gf-button-ghost')
    const status = mounted.find('header [role="status"]')
    expect(status.exists()).toBe(ready)
    if (ready) {
      expect(status.attributes('aria-live')).toBe('polite')
      expect(status.text()).toContain(i18n.global.t('schedule.majorConfigReady'))
    }
    await toggle.trigger('click')
    expect(mounted.get('header h2').text()).toBe(i18n.global.t('schedule.configTitle'))
    expect(mounted.get('header button').element).toBe(toggle.element)
    expect(toggle.attributes('aria-expanded')).toBe('false')
    expect(mounted.find('header [role="status"]').exists()).toBe(ready)
    expect(toggle.classes()).toContain(ready ? 'gf-button-ghost' : 'gf-button-primary')
    expect(toggle.text()).toBe(i18n.global.t('schedule.expandSettings'))
    const summary = mounted.get('[data-testid="schedule-config-collapsed-bar"]')
    expect(summary.text()).not.toContain('2024')
    expect(summary.text()).toContain(ready ? '计算机科学与技术' : i18n.global.t('schedule.unselectedMajor'))
    await toggle.trigger('click')
    await flushPromises()
    expect(mounted.get('header button').element).toBe(toggle.element)
    expect(toggle.attributes('aria-expanded')).toBe('true')
    expect(toggle.text()).toBe(i18n.global.t('schedule.collapseSettings'))
    expect(mounted.find('[data-testid="schedule-config-expanded-wrap"]').isVisible()).toBe(true)
  })
})

