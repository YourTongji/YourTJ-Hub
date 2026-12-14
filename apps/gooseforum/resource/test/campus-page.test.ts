// @vitest-environment happy-dom
import { flushPromises, mount } from '@vue/test-utils'
import { afterEach, beforeEach, expect, test, vi } from 'vitest'
import { createI18n } from 'vue-i18n'
import zh from '../src/locales/zh'
import en from '../src/locales/en'
import ja from '../src/locales/ja'
import de from '../src/locales/de'
import type { CampusDataset, CampusDatasetKey, CampusStatus, LayoutPayload } from '@gooseforum/client'
import { CampusError } from '../src/runtime/campus-api'
import CampusPage from '../src/site/pages/CampusPage.vue'
import EmptyState from '../src/site/components/EmptyState.vue'

const api = vi.hoisted(() => ({ status: vi.fn(), dataset: vi.fn(), message: vi.fn(), confirm: vi.fn(), start: vi.fn(), exportCalendar: vi.fn() }))
vi.mock('@/runtime/campus-api', async original => ({
  ...await original<typeof import('../src/runtime/campus-api')>(), campusAPI: api,
}))
vi.mock('@/runtime/pk-api', () => ({ getPkSectionTimes: async () => ({ sectionTimes: [] }) }))
beforeEach(() => { sessionStorage.clear(); history.replaceState(null, '', '/campus') })
afterEach(() => { vi.restoreAllMocks(); vi.resetAllMocks() })
const status: CampusStatus = { enabled: true, binding: { maskedId: '***01', revision: 'first', needsAuthorization: false }, candidate: null }
function dataset(key: CampusDatasetKey): CampusDataset {
  return { key, status: 'ready', updatedAt: '2026-09-19T00:00:00Z', metrics: [], columns: [], rows: [], events: [], series: [] }
}
function setup(candidate: CampusStatus['candidate'] = null, userId = 42, revision = 'first', locale = 'zh', needsAuthorization = false) {
  api.status.mockResolvedValue({ ...status, binding: {...status.binding!, revision, needsAuthorization}, candidate })
  api.dataset.mockImplementation(async (key: CampusDatasetKey) => ({ ...dataset(key),
    metrics: key === 'summary' ? [{ label: '综合 GPA', value: '3.72', unit: '' }] : key === 'profile' ? [{ label: '姓名', value: '测试同学', unit: '' }] : key === 'calendar' ? [{ label: '教学周', value: '3', unit: '周' }] : [],
    messages: key === 'messages' ? Array.from({ length: 7 }, (_, i) => ({ id: String(i + 1), title: `校园通知 ${i + 1}`, publisher: '学校', publishedAt: '2026-09-19T10:00:00+08:00' })) : undefined,
  }))
  return mount(CampusPage, {
    props: { layout: { viewer: { isAuthenticated: true, id: userId } } as LayoutPayload, props: {} }, attachTo: document.body,
    global: { plugins: [createI18n({ legacy: false, locale, messages: { zh, en, ja, de } })] },
  })
}
async function clickTab(wrapper: ReturnType<typeof setup>, label: string) {
  await wrapper.findAll('nav[aria-label="校园内容"] button').find(b => b.text() === label)!.trigger('click')
  await flushPromises()
}

function exportSetup() {
  const wrapper = setup()
  const original = api.dataset.getMockImplementation()!
  api.dataset.mockImplementation(async (key: CampusDatasetKey) => ({ ...await original(key), events: key === 'timetable' ? [{ name: '数学', day: 1, start: 1, end: 2, weeks: [1], room: '', campus: '', teacher: '', credits: '' }] : [] }))
  return wrapper
}

test('exports all-term calendar via a private request and releases the download on exit', async () => {
  const wrapper = exportSetup()
  const create = vi.spyOn(URL, 'createObjectURL').mockReturnValue('blob:test-calendar')
  const revoke = vi.spyOn(URL, 'revokeObjectURL').mockImplementation(() => {})
  const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(function (this: HTMLAnchorElement) {
    expect(this.download).toBe('yourtj-courses-2026-09-14.ics')
  })
  api.exportCalendar.mockResolvedValue({ filename: 'yourtj-courses-2026-09-14.ics', content: 'BEGIN:VCALENDAR\r\nEND:VCALENDAR\r\n', eventCount: 24 })
  try {
    await flushPromises()
    await clickTab(wrapper, '我的课表')
    await wrapper.findAll('button').find(b => b.text() === '导出课程日历')!.trigger('click')
    await flushPromises()
    expect(api.exportCalendar).toHaveBeenCalledWith(expect.any(AbortSignal), true)
    expect(create.mock.calls[0]![0]).toMatchObject({ type: 'text/calendar;charset=utf-8' })
    expect(click).toHaveBeenCalledOnce()
    expect(wrapper.text()).toContain('24 次课程日程')
    await clickTab(wrapper, '校园概览')
    expect(revoke).toHaveBeenCalledWith('blob:test-calendar')
  } finally { wrapper.unmount() }
})

test('leaving the timetable cancels export and ignores late private content', async () => {
  const wrapper = exportSetup()
  const create = vi.spyOn(URL, 'createObjectURL')
  let resolve!: (value: unknown) => void
  api.exportCalendar.mockImplementation(() => new Promise(done => { resolve = done }))
  try {
    await flushPromises()
    await clickTab(wrapper, '我的课表')
    await wrapper.findAll('button').find(b => b.text() === '导出课程日历')!.trigger('click')
    const signal = api.exportCalendar.mock.calls[0]![0] as AbortSignal
    await clickTab(wrapper, '校园概览')
    expect(signal.aborted).toBe(true)
    resolve({ filename: 'private.ics', content: 'private late data', eventCount: 1 })
    await flushPromises()
    expect(create).not.toHaveBeenCalled()
  } finally { wrapper.unmount() }
})

test('export failures stay visible and can be retried without downloading', async () => {
  const wrapper = exportSetup()
  const create = vi.spyOn(URL, 'createObjectURL')
  api.exportCalendar.mockRejectedValue(new CampusError('campus.calendarIncomplete', '课表缺少周次'))
  try {
    await flushPromises()
    await clickTab(wrapper, '我的课表')
    const button = wrapper.findAll('button').find(b => b.text() === '导出课程日历')!
    await button.trigger('click')
    await flushPromises()
    expect(wrapper.get('[role="alert"]').text()).toBe('课表缺少周次')
    expect(button.attributes('disabled')).toBeUndefined()
    expect(create).not.toHaveBeenCalled()
  } finally { wrapper.unmount() }
})

test('home shows the personal day and latest messages without loading academic records or tool links', async () => {
  const wrapper = setup()
  try {
    await flushPromises()
    expect(wrapper.text()).toContain('测试同学')
    expect(wrapper.text()).toContain('第 3 周')
    expect(wrapper.text()).not.toContain('GPA')
    expect(wrapper.text()).not.toContain('学分进度')
    expect(wrapper.find('a[href="/schedule"]').exists()).toBe(false)
    expect(api.dataset.mock.calls.map(c => c[0])).not.toContain('grades')
    expect(api.dataset.mock.calls.map(c => c[0])).not.toContain('summary')
    expect(wrapper.text()).toContain('校园通知 5')
    expect(wrapper.text()).not.toContain('校园通知 6')
    await clickTab(wrapper, '学业记录')
    expect(wrapper.text()).toContain('3.72')
  } finally { wrapper.unmount() }
})

function creditSetup(completed: string | undefined, required: string | undefined) {
  const wrapper = setup()
  const original = api.dataset.getMockImplementation()!
  api.dataset.mockImplementation(async (key: CampusDatasetKey) => ({ ...await original(key),
    metrics: key === 'summary' ? [
      ...(required === undefined ? [] : [{ label: '要求学分', value: required, unit: '学分' }]),
      ...(completed === undefined ? [] : [{ label: '已修学分', value: completed, unit: '学分' }]),
    ] : key === 'grades' ? [{ label: '已获学分', value: '60', unit: '学分' }] : [],
  }))
  return wrapper
}

test.each([undefined, '', ' \t ', 'N/A', 'NaN', 'Infinity', '-Infinity'])(
  'academic progress does not turn unknown completed credits (%s) into zero', async completed => {
    const wrapper = creditSetup(completed, '160')
    try {
      await flushPromises()
      await clickTab(wrapper, '学业记录')
      expect(wrapper.text()).toContain('160')
      expect(wrapper.text()).toContain('60')
      expect(wrapper.text()).not.toContain('学分进度')
      expect(wrapper.text()).not.toContain('0 / 160 学分')
    } finally { wrapper.unmount() }
  },
)

test.each([undefined, '', ' \t ', 'N/A', 'NaN', 'Infinity', '-Infinity', '0', '-160'])(
  'academic progress requires a known positive total (%s)', async required => {
    const wrapper = creditSetup('40', required)
    try {
      await flushPromises()
      await clickTab(wrapper, '学业记录')
      expect(wrapper.text()).toContain('40')
      expect(wrapper.text()).not.toContain('学分进度')
    } finally { wrapper.unmount() }
  },
)

test.each([
  { completed: '0', display: '0', width: '0%' },
  { completed: '0.00', display: '0', width: '0%' },
  { completed: ' 40.5 ', display: '40.5', width: '25.3125%' },
  { completed: '200', display: '200', width: '100%' },
  { completed: '-2', display: '-2', width: '0%' },
])('academic progress preserves known credits and bounds its bar: $completed', async ({ completed, display, width }) => {
  const wrapper = creditSetup(completed, '160')
  try {
    await flushPromises()
    await clickTab(wrapper, '学业记录')
    expect(wrapper.text()).toContain(`${display} / 160 学分`)
    expect(wrapper.get('.h-2 > div').attributes('style')).toBe(`width: ${width};`)
  } finally { wrapper.unmount() }
})

test('academic progress labels the official source and exposes only the known total denominator', async () => {
  const wrapper = creditSetup('40.5', '160')
  try {
    await flushPromises()
    await clickTab(wrapper, '学业记录')
    expect(wrapper.text()).toContain('教务已修学分')
    expect(wrapper.text()).toContain('25.3%')
    expect(wrapper.text()).not.toContain('在修学分')
    expect(wrapper.get('[role="progressbar"]').attributes('aria-valuenow')).toBe('25.3125')
    expect(wrapper.text()).toContain('教务未提供按课程性质划分的已修学分')
  } finally { wrapper.unmount() }
})

test('academic progress clears missing credits after refresh and restores an explicit zero', async () => {
  const wrapper = creditSetup('40', '160')
  const original = api.dataset.getMockImplementation()!
  let completed: string | undefined = '40'
  api.dataset.mockImplementation(async (key: CampusDatasetKey) => {
    const value = await original(key)
    if (key !== 'summary') return value
    return { ...value, metrics: [
      { label: '要求学分', value: '160', unit: '学分' },
      ...(completed === undefined ? [] : [{ label: '已修学分', value: completed, unit: '学分' }]),
    ] }
  })
  try {
    await flushPromises()
    await clickTab(wrapper, '学业记录')
    expect(wrapper.text()).toContain('40 / 160 学分')
    completed = undefined
    await wrapper.get('button[aria-label="刷新校园数据"]').trigger('click')
    await flushPromises()
    expect(wrapper.text()).not.toContain('学分进度')
    completed = '0'
    await wrapper.get('button[aria-label="刷新校园数据"]').trigger('click')
    await flushPromises()
    expect(wrapper.text()).toContain('0 / 160 学分')
  } finally { wrapper.unmount() }
})

test('refresh after another tab changes identity clears the old identity even when new data fails', async () => {
  const wrapper = setup()
  try {
    await flushPromises()
    await clickTab(wrapper, '学业记录')
    expect(wrapper.text()).toContain('3.72')
    api.status.mockResolvedValue({ ...status, binding: { ...status.binding, revision: 'second', maskedId: '***02' } })
    api.dataset.mockRejectedValue(new Error('学校服务暂不可用'))
    await wrapper.get('button[aria-label="刷新校园数据"]').trigger('click')
    await flushPromises()
    expect(wrapper.text()).toContain('***02')
    expect(wrapper.text()).not.toContain('3.72')
  } finally { wrapper.unmount() }
})

test('message details render as text and are cleared when closed', async () => {
  const wrapper = setup()
  api.message.mockResolvedValue({ id: '1', title: '校园通知 1', publisher: '学校', publishedAt: '2026-09-19T10:00:00+08:00', content: '<script>unsafe()</script>正文', links: [] })
  try {
    await flushPromises()
    await wrapper.findAll('button').find(b => b.text().includes('校园通知 1'))!.trigger('click')
    await flushPromises()
    const dialog = document.querySelector('[role="dialog"]')!
    expect(dialog.textContent).toContain('<script>unsafe()</script>正文')
    expect(dialog.querySelector('script')).toBeNull()
    ;(dialog.querySelector('button[aria-label="关闭消息"]') as HTMLButtonElement).click()
    await flushPromises()
    expect(document.querySelector('[role="dialog"]')).toBeNull()
  } finally { wrapper.unmount() }
})


test('closing a message ignores its late response', async () => {
  const wrapper = setup()
  let resolve!: (value: unknown) => void
  api.message.mockImplementation(() => new Promise(done => { resolve = done }))
  try {
    await flushPromises()
    await wrapper.findAll('button').find(b => b.text().includes('校园通知 1'))!.trigger('click')
    await flushPromises()
    ;(document.querySelector('button[aria-label="关闭消息"]') as HTMLButtonElement).click()
    await flushPromises()
    resolve({ id: '1', content: '迟到的私密正文', links: [] })
    await flushPromises()
    expect(document.body.textContent).not.toContain('迟到的私密正文')
    expect(document.querySelector('[role="dialog"]')).toBeNull()
  } finally { wrapper.unmount() }
})


test('completed school authorization can be confirmed inside the message dialog and resumes that message', async () => {
  const wrapper = setup({ mode: 'reauthorize', maskedId: '***01', expiresAt: '2026-09-19T12:00:00Z' })
  api.message.mockRejectedValueOnce(new CampusError('campus.messageAuthorizationRequired', '需要更新授权'))
    .mockResolvedValue({ id: '1', title: '校园通知 1', publisher: '学校', publishedAt: '', content: '更新授权后的正文', links: [] })
  api.confirm.mockResolvedValue(null)
  try {
    await flushPromises()
    await wrapper.findAll('button').find(b => b.text().includes('校园通知 1'))!.trigger('click')
    await flushPromises()
    const dialog = document.querySelector('[role="dialog"]')!
    expect(dialog.textContent).toContain('学校认证已完成')
    const confirm = Array.from(dialog.querySelectorAll('button')).find(b => b.textContent === '确认更新授权')
    expect(confirm).toBeDefined()
    api.status.mockResolvedValue({ ...status, binding: { ...status.binding, revision: 'updated' } })
    confirm!.click()
    await flushPromises()
    expect(api.confirm).toHaveBeenCalledOnce()
    expect(api.message).toHaveBeenCalledTimes(2)
    expect(document.querySelector('[role="dialog"]')?.textContent).toContain('更新授权后的正文')
  } finally { wrapper.unmount() }
})


test('a failed confirmation stays visible inside the message dialog', async () => {
  const wrapper = setup({ mode: 'reauthorize', maskedId: '***01', expiresAt: '2026-09-19T12:00:00Z' })
  api.message.mockRejectedValue(new CampusError('campus.messageAuthorizationRequired', '需要更新授权'))
  api.confirm.mockRejectedValue(new Error('暂时无法保存授权，请重试'))
  try {
    await flushPromises()
    await wrapper.findAll('button').find(b => b.text().includes('校园通知 1'))!.trigger('click')
    await flushPromises()
    const dialog = document.querySelector('[role="dialog"]')!
    Array.from(dialog.querySelectorAll('button')).find(b => b.textContent === '确认更新授权')!.click()
    await flushPromises()
    expect(document.querySelector('[role="dialog"]')?.textContent).toContain('暂时无法保存授权，请重试')
    expect(api.message).toHaveBeenCalledOnce()
  } finally { wrapper.unmount() }
})

for (const scenario of ['present', 'removed', 'different-account', 'different-binding', 'expired', 'failed']) {
 test(`school round trip resumes only a valid message intent: ${scenario}`, async () => {
  vi.spyOn(window.location, 'assign').mockImplementation(() => {})
  api.start.mockResolvedValue({ url: 'https://school.test/authorize' })
  api.message.mockRejectedValue(new CampusError('campus.messageAuthorizationRequired', '需要更新授权'))
  const first = setup()
  await flushPromises()
  await clickTab(first, '校园消息')
  await first.findAll('button').find(b => b.text().includes('校园通知 1'))!.trigger('click')
  await flushPromises()
  Array.from(document.querySelectorAll('[role="dialog"] button')).find(b => b.textContent === '更新学校授权')!.dispatchEvent(new MouseEvent('click'))
  await flushPromises()
  expect(api.start).toHaveBeenCalledWith('reauthorize')
  const saved = sessionStorage.getItem('yourtj:campus-message-return')
  expect(saved).not.toBeNull()
  expect(saved).not.toContain('校园通知')
  first.unmount()
  if (scenario === 'expired') {
   const intent = JSON.parse(saved!)
   intent.expiresAt = Date.now() - 1
   sessionStorage.setItem('yourtj:campus-message-return', JSON.stringify(intent))
  }
  history.replaceState(null, '', `/campus?authorization=${scenario === 'failed' ? 'failed' : 'ready'}`)
  const second = setup({ mode: 'reauthorize', maskedId: '***01', expiresAt: 'later' }, scenario === 'different-account' ? 99 : 42, scenario === 'different-binding' ? 'other' : 'first')
  if (scenario === 'removed') api.dataset.mockImplementation(async (key: CampusDatasetKey) => ({...dataset(key), messages: []}))
  api.message.mockReset().mockResolvedValue({id:'1', title:'新标题', content:'恢复后的正文', links:[]})
  api.confirm.mockResolvedValue(null)
  try {
   await flushPromises()
   expect(sessionStorage.getItem('yourtj:campus-message-return')).toBeNull()
   api.status.mockResolvedValue({...status, binding: {...status.binding!, revision:'renewed'}})
   await second.findAll('button').find(b => b.text() === '确认更新授权')!.trigger('click')
   await flushPromises()
   if (scenario === 'present') {
    expect(second.find('nav button[aria-current="page"]').text()).toBe('校园消息')
    expect(api.message).toHaveBeenCalledWith('1', expect.any(AbortSignal))
    expect(document.querySelector('[role="dialog"]')?.textContent).toContain('恢复后的正文')
   } else { expect(api.message).not.toHaveBeenCalled() }
  } finally { second.unmount() }
 })
}

// Display translations must preserve school field identifiers and week/GPA calculations.
test.each([['en', 'My campus', 'Week 3', 'Academic records', 'Overall GPA', 'Export course calendar'], ['ja', 'マイキャンパス', '第 3 週', '学業記録', '総合 GPA', '授業カレンダーをエクスポート'], ['de', 'Mein Campus', 'Woche 3', 'Studienleistungen', 'Gesamt-GPA', 'Stundenplan exportieren']])('campus renders %s controls and academic labels', async (locale, title, week, grades, gpa, exportLabel) => {
  const wrapper = setup(null, 42, 'first', locale)
  try {
    await flushPromises()
    expect(wrapper.text()).toContain(title)
    expect(wrapper.text()).toContain(week)
    expect(wrapper.text()).not.toContain('换绑身份')
    expect(wrapper.text()).not.toContain('校园数据仅自己可见')
    await wrapper.findAll('nav button').find(b => b.text() === grades)!.trigger('click')
    await flushPromises()
    expect(wrapper.text()).toContain(gpa)
    expect(wrapper.text()).toContain('3.72')
    await wrapper.findAll('nav button')[1]!.trigger('click')
    await flushPromises()
    expect(wrapper.text()).toContain(exportLabel)
  } finally { wrapper.unmount() }
})

test('switching language updates the current greeting, wish and tabs without fetching private data again', async () => {
  vi.spyOn(Math, 'random').mockReturnValue(0)
  const wrapper = setup()
  try {
    await flushPromises()
    const calls = api.dataset.mock.calls.length
    expect(wrapper.text()).toContain(zh.campus.wish0)
    wrapper.vm.$i18n.locale = 'en'
    await flushPromises()
    expect(wrapper.text()).toContain(en.campus.wish0)
    expect(wrapper.text()).toContain(en.campus.title)
    expect(document.title).toContain(en.campus.title)
    expect(wrapper.text()).toContain('Week 3')
    expect(wrapper.text()).not.toContain('星期')
    expect(wrapper.text()).not.toContain(zh.campus.wish0)
    expect(api.dataset).toHaveBeenCalledTimes(calls)
    await wrapper.get('button[aria-label="Show another wish"]').trigger('click')
    expect(wrapper.text()).toContain(en.campus.wish1)
  } finally { wrapper.unmount() }
})

test('today displays the adjusted teaching day returned by the server, not the current weekday', async () => {
  vi.useFakeTimers({ toFake: ['Date'] })
  vi.setSystemTime(new Date('2026-09-20T01:00:00Z'))
  const wrapper = setup()
  const original = api.dataset.getMockImplementation()!
  api.dataset.mockImplementation(async (key: CampusDatasetKey) => ({ ...await original(key),
    teachingDay: key === 'today' ? { date: '2026-09-20', sourceDate: '2026-10-06', kind: 'makeup', label: '国庆补课', sectionCount: 11 } : undefined,
    events: key === 'today' ? [{ name: '第四周周二的数学', day: 2, start: 1, end: 2, weeks: [4], room: 'A101', campus: '', teacher: '', credits: '' }] : [],
  }))
  try {
    await flushPromises()
    expect(wrapper.text()).toContain('第四周周二的数学')
    expect(wrapper.text()).toContain('国庆补课')
    expect(wrapper.text()).toContain('2026-10-06')
  } finally { wrapper.unmount(); vi.useRealTimers() }
})

test('holiday notices and failed adjustment reads never fall back to original classes', async () => {
  vi.useFakeTimers({ toFake: ['Date'] })
  vi.setSystemTime(new Date('2026-10-01T01:00:00Z'))
  const wrapper = setup()
  const original = api.dataset.getMockImplementation()!
  api.dataset.mockImplementation(async (key: CampusDatasetKey) => ({ ...await original(key),
    status: key === 'today' ? 'empty' : 'ready',
    teachingDay: key === 'today' ? { date: '2026-10-01', sourceDate: '', kind: 'holiday', label: '国庆节', sectionCount: 11 } : undefined,
  }))
  try {
    await flushPromises()
    expect(wrapper.text()).toContain('国庆节：今天放假停课')
    const working = api.dataset.getMockImplementation()!
    api.dataset.mockImplementation(async (key: CampusDatasetKey) => {
      if (key === 'today') throw new CampusError('campus.rulesUnavailable', '调休规则暂不可用')
      return working(key)
    })
    await wrapper.get('button[aria-label="刷新校园数据"]').trigger('click')
    await flushPromises()
    expect(wrapper.text()).toContain('调休规则暂不可用')
    expect(wrapper.text()).not.toContain('今天放假停课')
    expect(wrapper.text()).not.toContain('今天没有安排课程')
  } finally { wrapper.unmount(); vi.useRealTimers() }
})

test('crossing Shanghai midnight reloads the server teaching day', async () => {
  vi.useFakeTimers({ toFake: ['Date', 'setInterval', 'clearInterval'] })
  vi.setSystemTime(new Date('2026-09-19T15:59:30Z'))
  const wrapper = setup()
  try {
    await flushPromises()
    api.dataset.mockClear()
    vi.advanceTimersByTime(60_000)
    await flushPromises()
    expect(api.dataset).toHaveBeenCalledWith('today', expect.any(AbortSignal))
    expect(api.dataset).toHaveBeenCalledWith('calendar', expect.any(AbortSignal))
  } finally { wrapper.unmount(); vi.useRealTimers() }
})

for (const lateResult of ['success', 'failure']) {
 test(`midnight replaces pending daily reads and fences their late ${lateResult}`, async () => {
  vi.useFakeTimers({ toFake: ['Date', 'setInterval', 'clearInterval'] })
  vi.setSystemTime(new Date('2026-09-19T15:59:30Z'))
  const wrapper = setup()
  const original = api.dataset.getMockImplementation()!
  const reads: Record<string, { signal: AbortSignal; resolve: (value: CampusDataset) => void; reject: (error: Error) => void }[]> = { today: [], calendar: [] }
  api.dataset.mockImplementation((key: CampusDatasetKey, signal: AbortSignal) => {
    if (!reads[key]) return original(key, signal)
    return new Promise<CampusDataset>((resolve, reject) => { reads[key]!.push({ signal, resolve, reject }) })
  })
  try {
    await flushPromises()
    expect(reads.today).toHaveLength(1)
    expect(reads.calendar).toHaveLength(1)
    vi.advanceTimersByTime(60_000)
    await flushPromises()
    expect(reads.today).toHaveLength(2)
    expect(reads.calendar).toHaveLength(2)
    for (const key of ['today', 'calendar']) {
      const old = reads[key]![0]!
      expect(old.signal.aborted).toBe(true)
      if (lateResult === 'success') old.resolve({ ...dataset(key as CampusDatasetKey),
        teachingDay: key === 'today' ? { date: '2026-09-19', sourceDate: '', kind: 'holiday', label: '过期假期', sectionCount: 11 } : undefined,
        metrics: key === 'calendar' ? [{ label: '教学周', value: '99', unit: '周' }] : [],
      })
      else old.reject(new Error('过期请求失败'))
    }
    await flushPromises()
    expect(wrapper.get('button[aria-label="刷新校园数据"]').attributes('disabled')).toBeDefined()
    reads.calendar![1]!.resolve({ ...dataset('calendar'), metrics: [{ label: '教学周', value: '4', unit: '周' }] })
    reads.today![1]!.resolve({ ...dataset('today'),
      teachingDay: { date: '2026-09-20', sourceDate: '2026-10-06', kind: 'makeup', label: '新一天补课', sectionCount: 11 },
      events: [{ name: '新一天的数学', day: 2, start: 1, end: 2, weeks: [4], room: '', campus: '', teacher: '', credits: '' }],
    })
    await flushPromises()
    expect(wrapper.text()).toContain('新一天的数学')
    expect(wrapper.text()).toContain('第 4 周')
    expect(wrapper.text()).not.toContain('过期')
    expect(wrapper.text()).not.toContain('第 99 周')
    expect(wrapper.get('button[aria-label="刷新校园数据"]').attributes('disabled')).toBeUndefined()
  } finally { wrapper.unmount(); vi.useRealTimers() }
 })
}

test('expired school authorization never presents unloaded datasets as loading', async () => {
 const wrapper = setup(null, 42, 'first', 'zh', true)
 try {
  await flushPromises()
  for (const tab of ['校园概览','我的课表','学业记录','校园消息']) {
   await clickTab(wrapper,tab)
   expect(wrapper.text()).not.toContain('正在读取')
   expect(wrapper.findAll('.animate-spin')).toHaveLength(0)
   expect(wrapper.text()).toContain('学校授权需要更新')
  }
  expect(api.dataset).not.toHaveBeenCalled()
  expect(api.start).not.toHaveBeenCalled()
 } finally { wrapper.unmount() }
})

test('expired authorization preserves cached records while marking every service as paused', async () => {
 const wrapper = setup()
 try {
  await flushPromises()
  await clickTab(wrapper, '学业记录')
  expect(wrapper.text()).toContain('3.72')
  await clickTab(wrapper, '连接状态')
  expect(wrapper.findAll('.divide-y .gf-badge-info').length).toBeGreaterThan(0)
  const reads = api.dataset.mock.calls.length
  api.status.mockResolvedValue({ ...status, binding: { ...status.binding!, needsAuthorization: true } })
  await wrapper.get('button[aria-label="刷新校园数据"]').trigger('click')
  await flushPromises()
  expect(wrapper.findAll('.divide-y .gf-badge-info')).toHaveLength(0)
  const services = wrapper.findAll('.divide-y .gf-badge')
  expect(services.length).toBeGreaterThan(0)
  expect(services.every(b => b.text() === '需重新授权')).toBe(true)
  expect(wrapper.text()).not.toContain('已连接')
  await clickTab(wrapper, '学业记录')
  expect(wrapper.text()).toContain('3.72')
  expect(wrapper.text()).toContain('学校授权需要更新')
  expect(api.dataset).toHaveBeenCalledTimes(reads)
  expect(api.start).not.toHaveBeenCalled()
 } finally { wrapper.unmount() }
})


test.each([0, 1, 2])('expired authorization hints follow locale changes on content tab %s without refetching', async index => {
  const wrapper = setup(null, 42, 'first', 'zh', true)
  try {
    await flushPromises()
    await wrapper.findAll('nav button')[index]!.trigger('click')
    await flushPromises()
    expect(wrapper.text().split(zh.campus.authorizationHint).length - 1).toBeGreaterThan(1)
    for (const [locale, messages] of [['en', en], ['ja', ja], ['de', de], ['zh', zh]] as const) {
      wrapper.vm.$i18n.locale = locale
      await flushPromises()
      expect(wrapper.text().split(messages.campus.authorizationHint).length - 1).toBeGreaterThan(1)
      if (index === 1) {
        const empty = wrapper.findAllComponents(EmptyState).find(item => item.props('title') === messages.campus.timetableUnavailable)!
        expect(empty.text()).toContain(messages.campus.authorizationHint)
        expect(wrapper.text()).not.toContain(messages.campus.schoolRetry)
      }
      for (const other of [zh, en, ja, de].filter(other => other !== messages)) {
        expect(wrapper.text()).not.toContain(other.campus.authorizationHint)
      }
      expect(wrapper.findAll('.animate-spin')).toHaveLength(0)
    }
    expect(api.status).toHaveBeenCalledOnce()
    expect(api.dataset).not.toHaveBeenCalled()
    expect(api.start).not.toHaveBeenCalled()
  } finally { wrapper.unmount() }
})

test('timetable authorization errors explain reauthorization instead of a school outage', async () => {
  const wrapper = setup()
  try {
    await flushPromises()
    api.dataset.mockRejectedValue(new CampusError('campus.authorizationRequired', 'School authorization expired'))
    await clickTab(wrapper, '我的课表')
    const empty = wrapper.findAllComponents(EmptyState).find(item => item.props('title') === zh.campus.timetableUnavailable)!
    expect(empty.text()).toContain(zh.campus.authorizationHint)
    expect(wrapper.text()).not.toContain(zh.campus.schoolRetry)
    expect(wrapper.text()).not.toContain('School authorization expired')
    expect(wrapper.findAll('.animate-spin')).toHaveLength(0)
    expect(api.start).not.toHaveBeenCalled()
  } finally { wrapper.unmount() }
})

test.each(['error', 'unavailable'])('timetable school retry guidance remains for ordinary %s responses', async result => {
  const wrapper = setup()
  try {
    await flushPromises()
    if (result === 'error') api.dataset.mockRejectedValue(new Error('School service offline'))
    else api.dataset.mockResolvedValue({ ...dataset('timetable'), status: 'unavailable' })
    await clickTab(wrapper, '我的课表')
    const empty = wrapper.findAllComponents(EmptyState).find(item => item.props('title') === zh.campus.timetableUnavailable)!
    expect(empty.text()).toContain(zh.campus.schoolRetry)
    expect(wrapper.text()).not.toContain(zh.campus.authorizationHint)
    if (result === 'error') expect(wrapper.text()).toContain('School service offline')
    expect(api.start).not.toHaveBeenCalled()
  } finally { wrapper.unmount() }
})

test('authorization errors discovered by a refresh preserve cached records', async () => {
  const wrapper = setup()
  const original = api.dataset.getMockImplementation()!
  api.dataset.mockImplementation(async (key: CampusDatasetKey) => ({
    ...await original(key),
    rows: key === 'grades' ? [['数学', '90']] : [],
  }))
  try {
    await flushPromises()
    await clickTab(wrapper, '学业记录')
    expect(wrapper.text()).toContain('数学')
    api.dataset.mockImplementation(async (key: CampusDatasetKey) => {
      if (key === 'grades') throw new CampusError('campus.authorizationRequired', zh.campus.errorAuthorization)
      return original(key)
    })
    await wrapper.get('button[aria-label="刷新校园数据"]').trigger('click')
    await flushPromises()
    expect(wrapper.text()).toContain(zh.campus.authorizationHint)
    expect(wrapper.text()).toContain('数学')
    expect(wrapper.text()).not.toContain(zh.campus.errorAuthorization)
  } finally { wrapper.unmount() }
})

test('authorization errors discovered by dataset requests follow locale changes', async () => {
  const wrapper = setup()
  try {
    await flushPromises()
    api.dataset.mockImplementation(async (key: CampusDatasetKey) => {
      if (key === 'grades' || key === 'summary') throw new CampusError('campus.authorizationRequired', zh.campus.errorAuthorization)
      return dataset(key)
    })
    await clickTab(wrapper, '学业记录')
    expect(wrapper.text().split(zh.campus.authorizationHint).length - 1).toBeGreaterThan(1)
    wrapper.vm.$i18n.locale = 'en'
    await flushPromises()
    expect(wrapper.text().split(en.campus.authorizationHint).length - 1).toBeGreaterThan(1)
    expect(wrapper.text()).not.toContain(zh.campus.errorAuthorization)
    expect(wrapper.text()).not.toContain(en.campus.errorAuthorization)
  } finally { wrapper.unmount() }
})
