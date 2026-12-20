// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, test, vi } from 'vitest'
import { flushPromises, mount, type VueWrapper } from '@vue/test-utils'

import { i18n } from '../src/runtime/i18n'

const getPkCalendars = vi.fn()
const getPkGrades = vi.fn()
const getPkMajors = vi.fn()
vi.mock('../src/runtime/pk-api', () => ({
  getPkCalendars: (...args: unknown[]) => getPkCalendars(...args),
  getPkGrades: (calendarId: number) => getPkGrades(calendarId),
  getPkMajors: (grade: number, calendarId: number) => getPkMajors(grade, calendarId),
}))

import ScheduleMajorSelector from '../src/site/components/schedule/ScheduleMajorSelector.vue'
import { useScheduleStore } from '../src/site/composables/useScheduleStore'

/** 三个 combobox：学期=0、年级=1、专业=2（顺序稳定，不依赖 locale 文案）。 */
function comboboxes(wrapper: VueWrapper) {
  return wrapper.findAll('[role="combobox"]')
}

/**
 * 打开第 index 个下拉并返回其选项。
 * SiteSelect 迁移 reka-ui 后：Trigger 用 pointerdown 打开（SelectTrigger.js
 * handlePointerOpen），选项经 SelectPortal 渲染到 body，须从 document 查询。
 */
async function openCombobox(wrapper: VueWrapper, index: number): Promise<Element[]> {
  await comboboxes(wrapper)[index].trigger('pointerdown', { button: 0, pageX: 10, pageY: 10 })
  await flushPromises()
  return [...document.querySelectorAll('[role="option"]')]
}

/** reka-ui SelectItem 用 pointerup 触发选择（SelectItem.js handleSelectCustomEvent）。 */
async function selectOption(wrapper: VueWrapper, option: Element) {
  option.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true, button: 0 }))
  option.dispatchEvent(new PointerEvent('pointerup', { bubbles: true, button: 0 }))
  await flushPromises()
}

/** 预置 store 中的已存选择（SchedulePage 挂载时 loadSolidify 的职责，测试直接设置）。 */
function setStoredSelection(selection: { calendarId?: number; grade?: number; major?: string }) {
  const store = useScheduleStore()
  store.state.majorSelected = {
    calendarId: selection.calendarId,
    grade: selection.grade,
    major: selection.major,
  }
}

describe('ScheduleMajorSelector 初始化加载', () => {
  /** 追踪当前 wrapper，afterEach 统一卸载并清理 portal 残留（全局 document 查询）。 */
  let mounted: VueWrapper | null = null

  beforeEach(() => {
    vi.resetAllMocks()
    localStorage.clear()
    setStoredSelection({})
    getPkCalendars.mockResolvedValue([{ calendarId: 121, calendarName: '2025-2026学年第2学期' }])
    mounted = null
  })

  afterEach(() => {
    mounted?.unmount()
    mounted = null
    // SiteSelect 选项经 SelectPortal 渲染到 body，卸载组件后清掉 portal 残留，
    // 避免下一个测试的全局 [role="option"] 查询命中上一个测试的选项。
    document.body.innerHTML = ''
  })

  test('无已存选择时：默认学期加载年级并写回 store，选年级可加载专业', async () => {
    // 回归（PR #323 review P1）：自动恢复不会触发用户选择事件，
    // 必须把最终学期写回 store；否则选年级时 calendarId 为 undefined，专业永远加载不出。
    getPkGrades.mockResolvedValue([2025, 2024])
    getPkMajors.mockResolvedValue([{ code: '00301', name: '2025(00301 数学类)' }])

    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    const wrapper = mounted
    await flushPromises()

    // 默认第一个学期（121）已加载年级，且 store 中的学期已写回。
    expect(getPkGrades).toHaveBeenCalledWith(121)
    const store = useScheduleStore()
    expect(store.state.majorSelected.calendarId).toBe(121)

    // Grade 下拉应包含年级选项（打开后可见 2025/2024）。
    const options = await openCombobox(wrapper, 1)
    const optionTexts = options.map((o) => o.textContent)
    expect(optionTexts).toContain('2025')
    expect(optionTexts).toContain('2024')

    // 用户选择年级 2025 后，用已写回的 calendarId 加载专业。
    const option = options.find((o) => o.textContent === '2025')
    await selectOption(wrapper, option!)
    expect(getPkMajors).toHaveBeenCalledWith(2025, 121)
  })

  test('专业选择框在原位置输入关键词筛选并选择专业', async () => {
    setStoredSelection({ calendarId: 121, grade: 2025, major: '00301' })
    getPkGrades.mockResolvedValue([2025])
    getPkMajors.mockResolvedValue([
      { code: '00301', name: '2025(00301 数学类)' },
      { code: '00401', name: '2025(00401 物理学类)' },
    ])

    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    const wrapper = mounted
    await flushPromises()

    const input = wrapper.get<HTMLInputElement>('[data-testid="schedule-major-combobox-input"]')
    expect(input.element).toBe(comboboxes(wrapper)[2].element)
    expect(input.element.value).toContain('数学类')
    expect(document.querySelector('[data-testid="site-select-search-input"]')).toBeNull()

    await input.setValue('物理')
    await flushPromises()

    const options = [...document.querySelectorAll('[role="option"]')]
    expect(options.map((option) => option.textContent)).toEqual([expect.stringContaining('物理学类')])

    options[0].dispatchEvent(new MouseEvent('click', { bubbles: true }))
    await flushPromises()
    expect(useScheduleStore().state.majorSelected.major).toBe('00401')
  })
  test('localStorage 有完整选择时恢复年级+专业', async () => {
    setStoredSelection({ calendarId: 121, grade: 2025, major: '00301' })
    getPkGrades.mockResolvedValue([2025, 2024])
    getPkMajors.mockResolvedValue([{ code: '00301', name: '2025(00301 数学类)' }])

    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    const wrapper = mounted
    await flushPromises()

    expect(getPkGrades).toHaveBeenCalledWith(121)
    expect(getPkMajors).toHaveBeenCalledWith(2025, 121)
    // 已选年级显示在下拉 trigger，专业显示在原位置的可输入 combobox。
    expect(comboboxes(wrapper)[1].text()).toContain('2025')
    expect((comboboxes(wrapper)[2].element as HTMLInputElement).value).toContain('00301')
  })

  test('localStorage 学期已不存在时回退第一个学期并加载年级', async () => {
    // 旧学期（如 122）被同步清空后，恢复逻辑应回退到当前学期并加载年级，
    // 而不是按失效的 calendarId 请求空数据。
    setStoredSelection({ calendarId: 122, grade: 2025, major: '00301' })
    getPkGrades.mockResolvedValue([2025, 2024])
    getPkMajors.mockResolvedValue([])

    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    const wrapper = mounted
    await flushPromises()

    expect(getPkGrades).toHaveBeenCalledWith(121)

    // P1：回退后 store 必须使用有效学期，旧学期/年级/专业清空（防跨学期污染）。
    const store = useScheduleStore()
    expect(store.state.majorSelected.calendarId).toBe(121)
    expect(store.state.majorSelected.grade).toBeUndefined()
    expect(store.state.majorSelected.major).toBeUndefined()

    // 回退后年级下拉有数据，且用户重新选年级可用新学期加载专业。
    const options = await openCombobox(wrapper, 1)
    expect(options.map((o) => o.textContent)).toContain('2025')
  })

  test('localStorage 学期已不存在时清空旧学期已选课程', async () => {
    // P1：替换失效学期时清掉旧学期课程缓存（对齐手动切换学期的行为）。
    const store = useScheduleStore()
    store.pushStagedCourse({
      courseCode: '122004',
      courseName: '高等数学(122004)',
      courseNameReserved: '高等数学',
      credit: 4,
      courseType: '必',
      teacher: [],
      status: 1,
      courseDetail: [],
    })
    setStoredSelection({ calendarId: 122, grade: 2025, major: '00301' })
    getPkGrades.mockResolvedValue([2025, 2024])
    getPkMajors.mockResolvedValue([])

    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    await flushPromises()

    expect(store.state.commonLists.stagedCourses).toEqual([])
  })

  test('回退清空旧学期课程后立即持久化（刷新不复活）', async () => {
    // 回归：resetSelection 曾不写 localStorage，换学期/年级/专业清空的课程
    // 只停留在内存，刷新后 loadSolidify 用旧数据覆盖内存，课程"复活"。
    const store = useScheduleStore()
    store.pushStagedCourse({
      courseCode: '122004',
      courseName: '高等数学(122004)',
      courseNameReserved: '高等数学',
      credit: 4,
      courseType: '必',
      teacher: [],
      status: 1,
      courseDetail: [],
    })
    // 旧学期课程此前已持久化（用户上次使用时 solidify 过）。
    store.solidify()
    expect(localStorage.getItem('pk.plans')).toContain('122004')
    setStoredSelection({ calendarId: 122, grade: 2025, major: '00301' })
    getPkGrades.mockResolvedValue([2025, 2024])
    getPkMajors.mockResolvedValue([])

    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    await flushPromises()

    // 内存清空的同时 localStorage 也同步清空。
    expect(store.state.commonLists.stagedCourses).toEqual([])
    expect(localStorage.getItem('pk.plans')).not.toContain('122004')

    // 模拟刷新/重进：loadSolidify 不得把旧学期课程复活。
    store.loadSolidify()
    expect(store.state.commonLists.stagedCourses).toEqual([])
  })
})
describe('ScheduleMajorSelector 快速清除与整体清空', () => {
  let mounted: VueWrapper | null = null

  beforeEach(() => {
    vi.resetAllMocks()
    localStorage.clear()
    setStoredSelection({})
    getPkCalendars.mockResolvedValue([
      { calendarId: 121, calendarName: '2025-2026学年第2学期' },
      { calendarId: 120, calendarName: '2025-2026学年第1学期' },
    ])
    getPkGrades.mockResolvedValue([2025, 2024])
    getPkMajors.mockResolvedValue([{ code: '00301', name: '2025(00301 数学类)' }])
    mounted = null
  })

  afterEach(() => {
    mounted?.unmount()
    mounted = null
    document.body.innerHTML = ''
  })

  test('切换年级立即清空专业，同代码的选项返回后也不自动选中', async () => {
    setStoredSelection({ calendarId: 121, grade: 2025, major: '00301' })
    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    await flushPromises()
    const input = mounted.get<HTMLInputElement>('[data-testid="schedule-major-combobox-input"]')
    expect(input.element.value).toContain('数学类')
    let finish!: (value: { code: string; name: string }[]) => void
    getPkMajors.mockReturnValueOnce(new Promise(resolve => { finish = resolve }))
    const grades = await openCombobox(mounted, 1)
    await selectOption(mounted, grades.find(o => o.textContent === '2024')!)
    expect(input.element.value).toBe('')
    expect(useScheduleStore().state.majorSelected).toMatchObject({ calendarId: 121, grade: 2024, major: undefined, majorName: undefined })
    finish([{ code: '00301', name: '2024(00301 数学类)' }])
    await flushPromises()
    expect(input.element.value).toBe('')
    expect(input.element.disabled).toBe(false)
  })

  test('切换学期立即清空年级和专业，旧学期的年级请求不能覆盖新选项', async () => {
    setStoredSelection({ calendarId: 121, grade: 2025, major: '00301' })
    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    await flushPromises()
    let finish!: (value: number[]) => void
    getPkGrades.mockReturnValueOnce(new Promise(resolve => { finish = resolve }))
    const terms = await openCombobox(mounted, 0)
    await selectOption(mounted, terms.find(o => o.textContent?.includes('第1学期'))!)
    const [, grade, major] = comboboxes(mounted)
    expect(grade.text()).toContain(i18n.global.t('schedule.selectPlaceholder'))
    expect((major.element as HTMLInputElement).value).toBe('')
    expect((major.element as HTMLInputElement).disabled).toBe(true)
    expect(useScheduleStore().state.majorSelected).toMatchObject({ calendarId: 120, grade: undefined, major: undefined, majorName: undefined })
    const nextTerms = await openCombobox(mounted, 0)
    await selectOption(mounted, nextTerms.find(o => o.textContent?.includes('第2学期'))!)
    finish([2023])
    await flushPromises()
    expect((await openCombobox(mounted, 1)).map(o => o.textContent)).toEqual(['2025', '2024'])
  })

  test('恢复专业期间改选年级，迟到的旧专业不能回填', async () => {
    setStoredSelection({ calendarId: 121, grade: 2025, major: '00301' })
    let finish!: (value: { code: string; name: string }[]) => void
    getPkMajors.mockReturnValueOnce(new Promise(resolve => { finish = resolve }))
    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    await flushPromises()
    expect(getPkMajors).toHaveBeenCalledWith(2025, 121)
    const grades = await openCombobox(mounted, 1)
    await selectOption(mounted, grades.find(o => o.textContent === '2024')!)
    expect(getPkMajors).toHaveBeenCalledWith(2024, 121)
    finish([{ code: '00301', name: '旧专业' }])
    await flushPromises()
    const input = mounted.get<HTMLInputElement>('[data-testid="schedule-major-combobox-input"]')
    expect(input.element.value).toBe('')
    expect(useScheduleStore().state.majorSelected).toMatchObject({ grade: 2024, major: undefined })
  })

  test('研究生模式只保留学期一项，按 graduate 拉取学期且不加载年级', async () => {
    const store = useScheduleStore()
    store.state.audience = 'graduate'
    getPkCalendars.mockResolvedValue([{ calendarId: 4503599627370619, calendarName: '2026-2027学年第2学期' }])
    try {
      mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
      await flushPromises()

      expect(getPkCalendars).toHaveBeenCalledWith('graduate')
      expect(getPkGrades).not.toHaveBeenCalled()
      expect(comboboxes(mounted)).toHaveLength(1)
      expect(store.state.majorSelected.calendarId).toBe(4503599627370619)
      expect(store.isMajorSelected()).toBe(true)
      expect(mounted.text()).toContain(i18n.global.t('schedule.graduateHint'))
    } finally {
      store.state.audience = 'undergraduate'
    }
  })

  test('学期旁的分段按钮发出切换受众事件，当前受众按钮为按下状态', async () => {
    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    await flushPromises()

    const buttons = mounted.findAll('[data-testid="schedule-audience-switch"] button')
    expect(buttons.map((button) => button.attributes('aria-pressed'))).toEqual(['true', 'false'])
    await buttons[0].trigger('click')
    expect(mounted.emitted('switchAudience')).toBeUndefined()
    await buttons[1].trigger('click')
    expect(mounted.emitted('switchAudience')).toEqual([['graduate']])
  })

  test('点击清空已选配置重置学期、年级、专业', async () => {
    setStoredSelection({ calendarId: 121, grade: 2025, major: '00301' })
    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    const wrapper = mounted
    await flushPromises()

    const store = useScheduleStore()
    expect(store.state.majorSelected.calendarId).toBe(121)
    expect(store.state.majorSelected.grade).toBe(2025)
    expect(store.state.majorSelected.major).toBe('00301')

    const resetAllBtn = wrapper.find(`button[title="${i18n.global.t('schedule.resetSelectionHint')}"]`)
    expect(resetAllBtn.exists()).toBe(true)
    expect(resetAllBtn.text()).toContain(i18n.global.t('schedule.resetSelection'))

    await resetAllBtn.trigger('click')
    await flushPromises()

    expect(store.state.majorSelected.calendarId).toBeUndefined()
    expect(store.state.majorSelected.grade).toBeUndefined()
    expect(store.state.majorSelected.major).toBeUndefined()
    expect(comboboxes(wrapper)[0].text()).toContain(i18n.global.t('schedule.selectPlaceholder'))
    const grade = comboboxes(wrapper)[1]
    expect((grade.element as HTMLButtonElement).disabled).toBe(true)
    expect(grade.text()).toContain(i18n.global.t('schedule.selectCalendarFirst'))
    expect((comboboxes(wrapper)[2].element as HTMLInputElement).value).toBe('')

    const terms = await openCombobox(wrapper, 0)
    await selectOption(wrapper, terms[0])
    expect((grade.element as HTMLButtonElement).disabled).toBe(false)
    expect(grade.text()).toContain(i18n.global.t('schedule.selectPlaceholder'))
    expect(await openCombobox(wrapper, 1)).toHaveLength(2)
  })

  test('专业代码查询入口为中性文字按钮，支持 Hover 与 Click 打开指南 Popover', async () => {
    vi.useFakeTimers()
    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] }, attachTo: document.body })
    const wrapper = mounted
    await flushPromises()

    const trigger = wrapper.find('[data-testid="schedule-major-code-trigger"]')
    expect(trigger.exists()).toBe(true)
    expect(trigger.text()).toContain(i18n.global.t('schedule.majorCodeBadge'))
    expect(trigger.attributes('title')).toBe(i18n.global.t('schedule.majorCodeHelp'))
    // 辅助入口不与主操作争色：默认中性色，悬停/打开时才用主题色。
    expect(trigger.classes()).toContain('text-base-content/55')
    expect(trigger.classes()).not.toContain('bg-primary/10')
    expect(trigger.classes()).toContain('cursor-help')

    // 上层菜单消失后鼠标未移动，不应自动打开指南。
    await trigger.trigger('mouseenter')
    vi.advanceTimersByTime(150)
    await flushPromises()
    expect(document.body.textContent).not.toContain(i18n.global.t('schedule.majorCodeGuideTitle'))

    await trigger.trigger('mousemove')
    vi.advanceTimersByTime(150)
    await flushPromises()

    expect(document.body.textContent).toContain(i18n.global.t('schedule.majorCodeGuideTitle'))

    // 移出 hover (mouseleave)
    await trigger.trigger('mouseleave')
    vi.advanceTimersByTime(260)
    await flushPromises()

    // 点击固定打开
    await trigger.trigger('click')
    await flushPromises()
    expect(document.body.textContent).toContain(i18n.global.t('schedule.majorCodeGuideTitle'))

    vi.useRealTimers()
  })
})

describe('ScheduleMajorSelector issue #795：首次上下文初始化不误清已同步方案', () => {
  let mounted: VueWrapper | null = null

  /** 构造一条「已从云端采用、含课程」的方案，模拟设备 B 登录后的本地状态。 */
  function planWithCloudCourse() {
    return {
      id: 'plan_cloud_1',
      name: '方案一',
      createdAt: 1710000000000,
      stagedCourses: [
        {
          courseCode: '122004',
          courseName: '高等数学(122004)',
          courseNameReserved: '高等数学',
          credit: 4,
          courseType: '必',
          teacher: [],
          status: 1,
          courseDetail: [],
        },
      ],
      selectedCourses: ['122004'],
      customEvents: [],
    }
  }

  beforeEach(() => {
    vi.resetAllMocks()
    localStorage.clear()
    getPkCalendars.mockResolvedValue([{ calendarId: 121, calendarName: '2025-2026学年第2学期' }])
    getPkGrades.mockResolvedValue([2025, 2024])
    getPkMajors.mockResolvedValue([
      { code: '00301', name: '2025(00301 数学类)' },
      { code: '00401', name: '2025(00401 物理学类)' },
    ])
    mounted = null
  })

  afterEach(() => {
    mounted?.unmount()
    mounted = null
    document.body.innerHTML = ''
  })

  test.each(['连续完成', '选学期后刷新', '选年级后刷新'])('首次上下文 %s：全程保留云端方案课程', async (checkpoint) => {
    const store = useScheduleStore()
    // 设备 B：localStorage 无任何学期选择（首次登录排课页），
    // 但方案已通过 useScheduleSync.perform 从云端采用（含课程，内容非空）。
    store.state.majorSelected = { calendarId: undefined, grade: undefined, major: undefined }
    store.state.plans = [planWithCloudCourse()]
    store.state.activePlanId = 'plan_cloud_1'

    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    let wrapper = mounted
    await flushPromises()

    // 挂载自动回填首个学期：向导第 1 步，方案课程必须原样保留
    // （修复前 restoreSelection 走 resetSelection() 直接清空并固化上传）。
    expect(store.state.majorSelected.calendarId).toBe(121)
    expect(store.state.plans[0].stagedCourses).toHaveLength(1)

    async function reloadSelector() {
      mounted!.unmount()
      document.body.innerHTML = ''
      store.loadSolidify()
      mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
      wrapper = mounted
      await flushPromises()
    }
    if (checkpoint === '选学期后刷新') await reloadSelector()

    // 向导第 2 步：选年级 2025。
    const gradeOptions = await openCombobox(wrapper, 1)
    await selectOption(wrapper, gradeOptions.find((o) => o.textContent === '2025')!)
    expect(store.state.majorSelected.grade).toBe(2025)
    expect(store.state.plans[0].stagedCourses).toHaveLength(1)

    if (checkpoint === '选年级后刷新') await reloadSelector()

    // 向导第 3 步：选专业（含原位置关键词筛选），向导完成。
    const input = wrapper.get<HTMLInputElement>('[data-testid="schedule-major-combobox-input"]')
    await input.setValue('物理')
    await flushPromises()
    const options = [...document.querySelectorAll('[role="option"]')]
    options
      .find((o) => o.textContent?.includes('物理学类'))!
      .dispatchEvent(new MouseEvent('click', { bubbles: true }))
    await flushPromises()

    expect(store.state.majorSelected.major).toBe('00401')
    // 唯一验收点：云端同步下来的方案课程全程未被清空（不扩散空方案）。
    expect(store.state.plans[0].stagedCourses).toHaveLength(1)
    expect(store.state.plans[0].selectedCourses).toEqual(['122004'])
  })

  test('已建立上下文（本地已存选择）后：变更专业先确认，取消保留，确认后清空方案课程', async () => {
    const store = useScheduleStore()
    store.state.majorSelected = { calendarId: 121, grade: 2025, major: '00301' }
    store.state.plans = [planWithCloudCourse()]
    store.state.activePlanId = 'plan_cloud_1'

    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    const wrapper = mounted
    await flushPromises()
    expect(store.state.plans[0].stagedCourses).toHaveLength(1)

    // 已建立上下文后改选专业 = 真实变更：按历史语义清空全部方案的课程。
    const input = wrapper.get<HTMLInputElement>('[data-testid="schedule-major-combobox-input"]')
    await input.setValue('物理')
    await flushPromises()
    const options = [...document.querySelectorAll('[role="option"]')]
    const pickPhysics = () => [...document.querySelectorAll('[role="option"]')]
      .find((o) => o.textContent?.includes('物理学类'))!
      .dispatchEvent(new MouseEvent('click', { bubbles: true }))
    options.find((o) => o.textContent?.includes('物理学类'))!.dispatchEvent(new MouseEvent('click', { bubbles: true }))
    await flushPromises()

    // 清空不可撤销：先弹确认，取消时上下文与课程都不变。
    const dialog = () => document.querySelector('[data-testid="schedule-context-change-dialog"]')
    expect(dialog()).not.toBeNull()
    expect(store.state.majorSelected.major).toBe('00301')
    const cancel = [...dialog()!.querySelectorAll('button')].find((b) => b.textContent?.includes(i18n.global.t('schedule.cancel')))!
    cancel.click()
    await flushPromises()
    expect(dialog()).toBeNull()
    expect(store.state.majorSelected.major).toBe('00301')
    expect(store.state.plans[0].stagedCourses).toHaveLength(1)

    await input.setValue('物理')
    await flushPromises()
    pickPhysics()
    await flushPromises()
    const confirm = [...dialog()!.querySelectorAll('button')].find((b) => b.textContent?.includes(i18n.global.t('schedule.contextChangeConfirm')))!
    confirm.click()
    await flushPromises()

    expect(store.state.majorSelected.major).toBe('00401')
    expect(store.state.plans[0].stagedCourses).toEqual([])
    expect(store.state.plans[0].selectedCourses).toEqual([])
  })

  test.each(['00301', undefined])('已存学期失效时，无论是否选过专业 %s 均清空旧学期课程', async (major) => {
    const store = useScheduleStore()
    // 设备已有学期 122 的选择（已失效），方案含课程 → 回退 121 时清空旧课程。
    store.state.majorSelected = { calendarId: 122, grade: 2025, major }
    store.state.plans = [planWithCloudCourse()]
    store.state.activePlanId = 'plan_cloud_1'

    mounted = mount(ScheduleMajorSelector, { global: { plugins: [i18n] } })
    await flushPromises()

    expect(store.state.majorSelected.calendarId).toBe(121)
    // 失效学期的旧课程属于另一上下文，回退到新学期的清空语义保留。
    expect(store.state.plans[0].stagedCourses).toEqual([])
  })
})
