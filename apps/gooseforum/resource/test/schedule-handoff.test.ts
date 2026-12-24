import { afterEach, beforeEach, describe, expect, test, vi } from 'vitest'
import { MAX_PLANS, useScheduleStore } from '../src/site/composables/useScheduleStore'
import {
  HANDOFF_MAX_ITEMS,
  HandoffImportError,
  buildHandoffPrompt,
  encodeHandoff,
  handoffTokenFromHash,
  importHandoff,
  parseHandoff,
} from '../src/site/utils/scheduleHandoff'
import type { PkCourse, PkCourseDetail } from '../src/site/types/pk'

function detail(code: string, day: number): PkCourseDetail {
  return {
    code,
    campus: '四平路校区',
    teachers: [{ teacherCode: 'T1', teacherName: '朱老师' }],
    teachingLanguage: '中文',
    arrangementInfo: [{
      arrangementText: '朱老师(T1) 星期一3-4节 [1-16] 南315',
      occupyDay: day,
      occupyTime: [3, 4],
      occupyWeek: Array.from({ length: 16 }, (_, index) => index + 1),
      occupyRoom: '南315',
      teacherAndCode: '朱老师(T1)',
    }],
  }
}

function course(courseCode: string, courseName: string, details: PkCourseDetail[] = []): PkCourse {
  return {
    courseCode,
    courseName,
    courseNameReserved: courseName,
    courseType: '必',
    credit: 2.5,
    status: 0,
    teacher: [],
    courseDetail: details,
  }
}

function makeWindow() {
  const storage = new Map<string, string>()
  return {
    localStorage: {
      getItem: (key: string) => storage.get(key) ?? null,
      setItem: (key: string, value: string) => storage.set(key, value),
      removeItem: (key: string) => storage.delete(key),
    },
  }
}

describe('parseHandoff', () => {
  const payload = { v: 1 as const, calendarId: 123, name: '来自助手的方案', items: [{ course: 'CCE3314', class: 'CCE331401' }, { course: 'CCE3316' }] }

  test('round-trips through the import link, a bare token and raw JSON', () => {
    const token = encodeHandoff(payload)
    expect(token).not.toMatch(/[+/=]/)
    expect(parseHandoff(`打开这个链接：http://hub.test/schedule#import=${token} 即可`)).toEqual({ ok: true, payload })
    expect(parseHandoff(token)).toEqual({ ok: true, payload })
    expect(parseHandoff(JSON.stringify(payload))).toEqual({ ok: true, payload })
    expect(handoffTokenFromHash(`#import=${token}`)).toBe(token)
    expect(handoffTokenFromHash('#plans')).toBeNull()
  })

  test('normalizes codes, drops duplicate courses and clips the plan name', () => {
    const result = parseHandoff(JSON.stringify({
      v: 1,
      calendarId: 9,
      name: `  ${'名'.repeat(60)}  `,
      items: [{ course: ' cce3314 ', class: 'cce331401' }, { course: 'CCE3314', class: 'CCE331402' }, { course: '122004', class: '' }],
    }))
    expect(result.ok && result.payload).toEqual({
      v: 1,
      calendarId: 9,
      name: '名'.repeat(40),
      items: [{ course: 'CCE3314', class: 'CCE331401' }, { course: '122004' }],
    })
  })

  test('explains what is wrong with unusable input', () => {
    expect(parseHandoff('not a plan')).toEqual({ ok: false, error: 'malformed' })
    expect(parseHandoff(JSON.stringify({ ...payload, v: 2 }))).toEqual({ ok: false, error: 'version' })
    expect(parseHandoff(JSON.stringify({ ...payload, calendarId: 'x' }))).toEqual({ ok: false, error: 'malformed' })
    expect(parseHandoff(JSON.stringify({ ...payload, items: [] }))).toEqual({ ok: false, error: 'items' })
    expect(parseHandoff(JSON.stringify({ ...payload, items: [{ course: 'DROP TABLE' }] }))).toEqual({ ok: false, error: 'items' })
    const tooMany = Array.from({ length: HANDOFF_MAX_ITEMS + 1 }, (_, index) => ({ course: `C${index + 10}` }))
    expect(parseHandoff(JSON.stringify({ ...payload, items: tooMany }))).toEqual({ ok: false, error: 'items' })
  })
})

describe('buildHandoffPrompt', () => {
  test('includes only the context that is known', () => {
    const t = (key: string, values?: Record<string, unknown>) => `${key.split('.').pop()} ${JSON.stringify(values ?? {})}`
    const prompt = buildHandoffPrompt(t, {
      skillUrl: 'http://hub.test/skills/yourtj-course-selection/SKILL.md',
      term: { id: 123 },
      current: [{ course: 'CCE3314', class: 'CCE331401' }, { course: 'CCE3316' }],
      wishes: '  ',
    })
    expect(prompt.split('\n').map((line) => line.split(' ')[0])).toEqual(['promptIntro', 'promptTerm', 'promptCurrent', 'promptOutro'])
    expect(prompt).toContain('CCE3314/CCE331401, CCE3316')
    expect(prompt).toContain('http://hub.test/skills/yourtj-course-selection/SKILL.md')
  })
})

describe('importHandoff', () => {
  beforeEach(() => {
    vi.stubGlobal('window', makeWindow())
    const store = useScheduleStore()
    store.clearStagedAndSelectedCourses()
    while (store.state.plans.length > 1) store.deletePlan(store.state.plans[0].id)
    store.deletePlan(store.state.plans[0].id)
    store.setMajorInfo({ calendarId: 123, grade: 2023, major: '10086' })
    store.setCompulsoryCourses([course('CCE3314', '土木工程施工基本原理', [detail('CCE331401', 1), detail('CCE331402', 3)])])
    store.setOptionalCourses([])
    store.setSearchedCourses([])
  })

  afterEach(() => {
    vi.unstubAllGlobals()
  })

  test('creates and activates a new plan, places chosen classes and reports misses', async () => {
    const store = useScheduleStore()
    const firstPlanId = store.state.activePlanId
    const api = {
      searchPkCourses: vi.fn(async ({ courseCode }: { courseCode?: string }) =>
        courseCode === 'CCE3316' ? [course('CCE3316', '工程经济学')] : []),
      getPkCourseDetails: vi.fn(async () => ({ CCE3316: [detail('CCE331601', 2)] })),
    }

    const result = await importHandoff(store, {
      v: 1,
      calendarId: 123,
      name: '助手方案',
      items: [{ course: 'CCE3314', class: 'CCE331402' }, { course: 'CCE3316', class: 'CCE331699' }, { course: 'XYZ999' }],
    }, api, MAX_PLANS)

    expect(result).toEqual({ planName: '助手方案', added: 2, placed: 1, missingCourses: ['XYZ999'], missingClasses: ['CCE331699'] })
    expect(api.searchPkCourses).toHaveBeenCalledTimes(2)
    expect(api.getPkCourseDetails).toHaveBeenCalledWith(123, ['CCE3314', 'CCE3316'])
    expect(store.state.plans).toHaveLength(2)
    expect(store.state.activePlanId).not.toBe(firstPlanId)
    expect(store.state.commonLists.stagedCourses.map((item) => [item.courseCode, item.courseType])).toEqual([['CCE3314', '必'], ['CCE3316', '选']])
    expect(store.state.timeTableData.map((row) => [row.code, row.courseName, row.occupyDay])).toEqual([['CCE331402', '土木工程施工基本原理', 3]])
    expect(store.state.plans.find((plan) => plan.id === firstPlanId)?.stagedCourses).toEqual([])
  })

  test('refuses another term and leaves the plans untouched when nothing resolves', async () => {
    const store = useScheduleStore()
    const api = { searchPkCourses: vi.fn(async () => []), getPkCourseDetails: vi.fn(async () => ({})) }

    await expect(importHandoff(store, { v: 1, calendarId: 999, items: [{ course: 'CCE3314' }] }, api, MAX_PLANS))
      .rejects.toMatchObject({ reason: 'calendarMismatch' })
    await expect(importHandoff(store, { v: 1, calendarId: 123, items: [{ course: 'XYZ999' }] }, api, MAX_PLANS))
      .rejects.toBeInstanceOf(HandoffImportError)
    expect(store.state.plans).toHaveLength(1)
  })
})
