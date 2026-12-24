import { afterEach, beforeEach, describe, expect, test, vi } from 'vitest'
import { i18n } from '../src/runtime/i18n'
import { MAX_PLANS, setSolidifyHook, useScheduleStore } from '../src/site/composables/useScheduleStore'
import {
  CUSTOM_EVENT_CODE_PREFIX,
  conflictBaseOf,
  createEmptyOccupied,
  deriveConflicts,
  insertOccupied,
  getCourseBaseCode,
} from '../src/site/utils/pkConflict'
import { currentWeekForDate, formatWeeksText } from '../src/site/utils/pkArrange'
import type { PkArrangement, PkCourseDetail, PkPlan, PkStagedCourse } from '../src/site/types/pk'

/** 展开的周次区间（如 range(1, 8) = [1..8]），对齐「1-8周」语义。 */
function range(from: number, to: number): number[] {
  return Array.from({ length: to - from + 1 }, (_, i) => from + i)
}

/** 与 store 同源的默认方案名（如「方案 {n}」），断言名称不依赖测试环境 locale。 */
function planName(n: number): string {
  return i18n.global.t('schedule.planDefaultName', { n })
}

function makeDetail(code: string, day: number, time: number[], weeks: number[]): PkCourseDetail {
  return {
    code,
    campus: '',
    teachers: [],
    teachingLanguage: '',
    arrangementInfo: [
      {
        arrangementText: '[1-8周] 周一 3-4节 A101',
        occupyDay: day,
        occupyTime: time,
        // 测试约定：传 [start, end] 两元素视为区间展开（对齐「1-8周」语义）。
        occupyWeek: weeks.length === 2 && weeks[1] > weeks[0] ? range(weeks[0], weeks[1]) : weeks,
        occupyRoom: 'A101',
        teacherAndCode: '张三(T001)',
      },
    ],
  }
}

function makeStaged(courseCode: string, details: PkCourseDetail[], credit = 3): PkStagedCourse {
  return {
    courseCode,
    courseName: courseCode,
    courseNameReserved: courseCode,
    credit,
    courseType: '必',
    teacher: [],
    status: 0,
    courseDetail: details,
  }
}

function makeStorage(initial: Record<string, string> = {}) {
  const storage = new Map<string, string>(Object.entries(initial))
  return {
    localStorage: {
      getItem: vi.fn((key: string) => storage.get(key) ?? null),
      setItem: vi.fn((key: string, value: string) => storage.set(key, value)),
      removeItem: vi.fn((key: string) => storage.delete(key)),
    },
  }
}

/** 读取 mock localStorage 已写入的 JSON。 */
function writtenJson(calls: ReturnType<typeof vi.fn>, key: string): any {
  for (const call of calls.mock.calls) {
    if (call[0] === key) {
      try {
        return JSON.parse(call[1])
      } catch {
        return undefined
      }
    }
  }
  return undefined
}

describe('useScheduleStore（v2 多方案 + 容忍式冲突）', () => {
  beforeEach(() => {
    vi.stubGlobal('window', makeStorage())
    const store = useScheduleStore()
    store.clearStagedAndSelectedCourses()
    store.setMajorInfo({ calendarId: undefined, grade: undefined, major: undefined })
    // 重置为单方案初始态（清掉上一用例遗留的多方案，再删最后一个触发自动补建）。
    while (store.state.plans.length > 1) {
      store.deletePlan(store.state.plans[0].id)
    }
    store.deletePlan(store.state.plans[0].id)
    store.setWeekView({ week: null, useCurrent: false })
  })

  afterEach(() => {
    vi.unstubAllGlobals()
  })

  test('stageCourse 无冲突时加入课表并更新占用', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3, 4], [1, 8])]))

    const result = store.stageCourse(makeDetail('122004.01', 1, [3, 4], [1, 8]))

    expect(result.added).toBe(true)
    expect(result.conflicts).toHaveLength(0)
    expect(store.state.timeTableData).toHaveLength(1)
    expect(store.state.occupied[2][0]).toHaveLength(1)
    // 排入课表后班级状态为待选（1）
    expect(store.state.commonLists.stagedCourses[0].courseDetail[0].status).toBe(1)
    // v2 结构化字段随入表写入（周次过滤渲染用）。
    expect(store.state.timeTableData[0].occupyWeek).toEqual([1, 2, 3, 4, 5, 6, 7, 8])
    expect(store.state.timeTableData[0].occupyRoom).toBe('A101')
  })

  test('容忍式冲突：冲突课仍入表并返回冲突列表（不再阻断）', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8]))

    store.setClickedCourseInfo({ courseCode: '122005', courseName: '英语' })
    store.pushStagedCourse(makeStaged('122005', [makeDetail('122005.01', 1, [3], [1, 8])]))
    const result = store.stageCourse(makeDetail('122005.01', 1, [3], [1, 8]))

    // 容忍式：加入成功，同时返回冲突标注。
    expect(result.added).toBe(true)
    expect(result.conflicts).toHaveLength(1)
    expect(result.conflicts?.[0].code).toBe('122004.01')
    // 两门课都入表。
    expect(store.state.timeTableData).toHaveLength(2)
    expect(store.state.occupied[2][0]).toHaveLength(2)
    // 冲突派生：两门课互相标注。
    const conflicts = deriveConflicts(store.state.occupied)
    expect(conflicts.get('122004')?.map((item) => item.code)).toContain('122005.01')
    expect(conflicts.get('122005')?.map((item) => item.code)).toContain('122004.01')
  })

  test('周次不重叠不判冲突（同天同节不同周）', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8]))

    store.setClickedCourseInfo({ courseCode: '122005', courseName: '英语' })
    store.pushStagedCourse(makeStaged('122005', [makeDetail('122005.01', 1, [3], [9, 16])]))
    const result = store.stageCourse(makeDetail('122005.01', 1, [3], [9, 16]))

    expect(result.added).toBe(true)
    expect(result.conflicts).toHaveLength(0)
    expect(deriveConflicts(store.state.occupied).size).toBe(0)
  })

  test('同课换班（同基础课号）不判冲突且隐式替换旧班', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(
      makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8]), makeDetail('122004.02', 2, [3], [1, 8])]),
    )
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8]))
    const result = store.stageCourse(makeDetail('122004.02', 2, [3], [1, 8]))

    expect(result.added).toBe(true)
    expect(result.conflicts).toHaveLength(0)
    // 旧班被替换：课表只剩新班。
    expect(store.state.timeTableData.map((course) => course.code)).toEqual(['122004.02'])
    expect(deriveConflicts(store.state.occupied).size).toBe(0)
  })

  test('saveSelectedCourses 后班级进入已选列表', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3, 4], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3, 4], [1, 8]))

    store.saveSelectedCourses()

    expect(store.state.commonLists.selectedCourses).toEqual(['122004.01'])
    expect(store.state.commonLists.stagedCourses[0].status).toBe(2)
  })

  test('saveSelectedCourses 无可保存课程时为空操作（不抛错）', () => {
    const store = useScheduleStore()

    expect(() => store.saveSelectedCourses()).not.toThrow()
    expect(store.state.commonLists.selectedCourses).toEqual([])
  })

  test('损坏的 localStorage 恢复后回退空方案', () => {
    vi.stubGlobal('window', {
      localStorage: {
        getItem: vi.fn(() => '{ 损坏的JSON'),
        setItem: vi.fn(),
        removeItem: vi.fn(),
      },
    })
    const store = useScheduleStore()
    store.loadSolidify()
    expect(store.state.plans).toHaveLength(1)
    expect(store.state.commonLists.stagedCourses).toEqual([])
    expect(store.state.occupied).toHaveLength(12)
    expect(store.state.timeTableData).toEqual([])
  })

  test('旧占位数据缺少 label 时回退默认文案，不泄漏 custom: 伪课号', () => {
    const storage = makeStorage({
      'pk.plans': JSON.stringify([
        {
          id: 'plan_legacy',
          name: '方案 1',
          createdAt: 1,
          stagedCourses: [],
          selectedCourses: [],
          customEvents: [
            { id: 'evt_legacy', label: '', day: 1, sections: [1], weeks: [1] },
          ],
        },
      ]),
      'pk.activePlanId': 'plan_legacy',
    })
    vi.stubGlobal('window', storage)

    const store = useScheduleStore()
    store.loadSolidify()

    const defaultLabel = i18n.global.t('schedule.customEventDefaultLabel')
    expect(store.state.plans[0].customEvents[0].label).toBe(defaultLabel)
    expect(store.state.timeTableData[0].courseName).toBe(defaultLabel)
    expect(store.state.timeTableData[0].courseName).not.toContain(CUSTOM_EVENT_CODE_PREFIX)
  })

  test('v1 → v2 迁移：旧键包装为单方案且旧键只读保留', () => {
    const legacyStaged = [makeStaged('122004', [makeDetail('122004.01', 1, [3, 4], [1, 8])])]
    const storage = makeStorage({
      'pk.stagedCourses': JSON.stringify(legacyStaged),
      'pk.selectedCourses': JSON.stringify(['122004.01']),
      // 无 pk.plans → 触发迁移。
    })
    vi.stubGlobal('window', storage)
    const store = useScheduleStore()
    store.loadSolidify()

    // 迁移为单方案。
    expect(store.state.plans).toHaveLength(1)
    expect(store.state.commonLists.stagedCourses[0].courseCode).toBe('122004')
    expect(store.state.commonLists.selectedCourses).toEqual(['122004.01'])
    // 派生态从方案数据重建（迁移源班级 status=0 → 无课表行）。
    expect(store.state.timeTableData).toEqual([])
    // 旧键未被删除。
    expect(storage.localStorage.removeItem).not.toHaveBeenCalledWith('pk.stagedCourses')
  })

  test('合法 localStorage 恢复（v2 plans 键）', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3, 4], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3, 4], [1, 8]))
    store.solidify()

    const restored = useScheduleStore()
    restored.loadSolidify()
    expect(restored.state.plans).toHaveLength(1)
    expect(restored.state.commonLists.stagedCourses[0].courseCode).toBe('122004')
    // 班级 status=1（待选）→ 重建后占用表/课表就绪。
    expect(restored.state.occupied[2][0][0].code).toBe('122004.01')
    expect(restored.state.timeTableData[0].occupyWeek).toEqual([1, 2, 3, 4, 5, 6, 7, 8])
  })

  test('方案 CRUD：新增/切换/删除/清空', () => {
    const store = useScheduleStore()
    const first = store.state.plans[0]

    // 方案一加课。
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8]))
    expect(store.state.commonLists.stagedCourses).toHaveLength(1)

    // 新建方案二并切换：镜像清空。
    const second = store.createPlan()!
    store.switchPlan(second.id)
    expect(store.state.activePlanId).toBe(second.id)
    expect(store.state.commonLists.stagedCourses).toHaveLength(0)
    expect(store.state.timeTableData).toHaveLength(0)

    // 方案二加另一门课。
    store.setClickedCourseInfo({ courseCode: 'G100', courseName: '通识' })
    store.pushStagedCourse(makeStaged('G100', [makeDetail('G100.01', 2, [5], [1, 16])]))
    store.stageCourse(makeDetail('G100.01', 2, [5], [1, 16]))

    // 切回方案一：数据恢复。
    store.switchPlan(first.id)
    expect(store.state.commonLists.stagedCourses[0].courseCode).toBe('122004')

    // 删除当前方案一：自动激活剩余方案。
    store.deletePlan(first.id)
    expect(store.state.plans.map((plan) => plan.id)).toEqual([second.id])
    expect(store.state.activePlanId).toBe(second.id)
    expect(store.state.commonLists.stagedCourses[0].courseCode).toBe('G100')

    // 清空当前方案：课程清空但方案壳保留。
    store.clearActivePlan()
    expect(store.state.plans).toHaveLength(1)
    expect(store.state.commonLists.stagedCourses).toHaveLength(0)
    expect(store.state.timeTableData).toHaveLength(0)
  })

  test('删除最后一个方案自动建空方案', () => {
    const store = useScheduleStore()
    const only = store.state.plans[0]
    store.deletePlan(only.id)
    expect(store.state.plans).toHaveLength(1)
    expect(store.state.plans[0].id).not.toBe(only.id)
    expect(store.state.activePlanId).toBe(store.state.plans[0].id)
  })

  test('删除唯一方案后自动补建回到「方案 1」（序号不再自增）', () => {
    const store = useScheduleStore()
    expect(store.state.plans).toHaveLength(1)
    expect(store.state.plans[0].name).toBe(planName(1))

    // 删除唯一的「方案 1」→ 自动补建仍为「方案 1」，而非「方案 2」。
    store.deletePlan(store.state.plans[0].id)
    expect(store.state.plans).toHaveLength(1)
    expect(store.state.plans[0].name).toBe(planName(1))

    // 再次删除 → 序号继续回落，不再循环自增。
    store.deletePlan(store.state.plans[0].id)
    expect(store.state.plans[0].name).toBe(planName(1))
  })

  test('新增方案序号取现存最大值 +1：删除中间方案后不与现存方案重名', () => {
    const store = useScheduleStore()
    const first = store.state.plans[0]
    expect(first.name).toBe(planName(1))

    const second = store.createPlan()
    expect(second).not.toBeNull()
    expect(second!.name).toBe(planName(2))

    const third = store.createPlan()
    expect(third).not.toBeNull()
    expect(third!.name).toBe(planName(3))

    // 已有 方案1/2/3，删除中间的「方案 2」→ 剩余 方案1/3 → 再新增应为「方案 4」。
    store.deletePlan(second!.id)
    const fourth = store.createPlan()
    expect(fourth).not.toBeNull()
    expect(fourth!.name).toBe(planName(4))
    // 新方案不与现存方案重名。
    expect(store.state.plans.map((plan) => plan.name).filter((name) => name === fourth!.name)).toHaveLength(1)
  })

  test('方案数量达到上限后 createPlan 返回 null（不再创建）', () => {
    const store = useScheduleStore()
    const created: PkPlan[] = []
    // 预置到 MAX_PLANS 个方案（含初始 1 个）。
    for (let i = 1; i < MAX_PLANS; i++) {
      const plan = store.createPlan()
      expect(plan).not.toBeNull()
      created.push(plan!)
    }
    expect(store.state.plans).toHaveLength(MAX_PLANS)

    // 到达上限：拒绝新增且不改变状态。
    expect(store.createPlan()).toBeNull()
    expect(store.state.plans).toHaveLength(MAX_PLANS)

    // 删除一个后可继续新增。
    store.deletePlan(created[0].id)
    expect(store.state.plans).toHaveLength(MAX_PLANS - 1)
    expect(store.createPlan()).not.toBeNull()
    expect(store.state.plans).toHaveLength(MAX_PLANS)
  })

  test('重命名方案：trim、空名拒绝、同名不动', () => {
    const store = useScheduleStore()
    const plan = store.state.plans[0]
    expect(plan.name).toBe(planName(1))

    // 成功：trim 后生效。
    expect(store.renamePlan(plan.id, '  新学期  ')).toBe(true)
    expect(plan.name).toBe('新学期')

    // 空名 / 纯空白拒绝。
    expect(store.renamePlan(plan.id, '')).toBe(false)
    expect(store.renamePlan(plan.id, '   ')).toBe(false)
    expect(plan.name).toBe('新学期')

    // 同名不动（含仅空白差异）。
    expect(store.renamePlan(plan.id, ' 新学期 ')).toBe(false)
    expect(plan.name).toBe('新学期')

    // 方案不存在。
    expect(store.renamePlan('no-such-plan', '任意')).toBe(false)
  })

  test('复制方案：深拷贝、换新 id、续号命名并追加', () => {
    const store = useScheduleStore()
    const first = store.state.plans[0]
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8]))
    store.addCustomEvent({ label: '有事', day: 5, sections: [1], weeks: [1, 2] })

    const copy = store.duplicatePlan(first.id)
    expect(copy).not.toBeNull()
    expect(copy!.id).not.toBe(first.id)
    // 续号命名：不与现存方案冲突。
    expect(copy!.name).toBe(planName(2))
    expect(store.state.plans).toHaveLength(2)
    expect(store.state.plans[1].id).toBe(copy!.id)

    // 深拷贝：改副本（含数组元素）不影响原方案。
    copy!.stagedCourses[0].courseDetail[0].status = 0
    copy!.customEvents.push({ id: 'evt_x', label: '新增', day: 1, sections: [1], weeks: [1] })
    expect(first.stagedCourses[0].courseDetail[0].status).toBe(1)
    expect(first.customEvents).toHaveLength(1)
  })

  test('复制方案：达到上限返回 null 且不改变状态', () => {
    const store = useScheduleStore()
    for (let i = 1; i < MAX_PLANS; i++) {
      expect(store.createPlan()).not.toBeNull()
    }
    expect(store.state.plans).toHaveLength(MAX_PLANS)

    expect(store.duplicatePlan(store.state.plans[0].id)).toBeNull()
    expect(store.state.plans).toHaveLength(MAX_PLANS)

    // 删除一个后可复制。
    store.deletePlan(store.state.plans[0].id)
    expect(store.state.plans).toHaveLength(MAX_PLANS - 1)
    expect(store.duplicatePlan(store.state.plans[0].id)).not.toBeNull()
    expect(store.state.plans).toHaveLength(MAX_PLANS)
  })

  test('学期/年级/专业变更清空所有方案（防跨学期污染）', () => {
    const store = useScheduleStore()
    store.createPlan()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8]))
    store.addCustomEvent({ label: '有事', day: 5, sections: [1, 2], weeks: [1, 2] })

    store.clearStagedAndSelectedCourses()

    for (const plan of store.state.plans) {
      expect(plan.stagedCourses).toEqual([])
      expect(plan.customEvents).toEqual([])
    }
    expect(store.state.timeTableData).toEqual([])
  })

  test('多日占位分别参与冲突检查，移除其中一天不影响其他天', () => {
    const store = useScheduleStore()
    const detail = makeDetail('122004.01', 5, [3], [1, 8])
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [detail]))
    store.stageCourse(detail)
    const slots = { label: '有事', sections: [3, 5], weeks: [2, 4] }
    const [mon, fri] = store.addCustomEvents([{ ...slots, day: 1 }, { ...slots, day: 5 }])
    expect(fri.id).not.toBe(mon.id)
    expect(store.stats().conflictCount).toBe(1)
    expect(store.state.occupied[4][4]).toHaveLength(1)
    store.removeCustomEvent(fri.id)
    expect(store.stats().conflictCount).toBe(0)
    expect(store.state.occupied[4][0]).toHaveLength(1)
    expect(store.state.occupied[4][4]).toHaveLength(0)
  })

  test('自定义占位的连续节次合并为一块，不连续的节次分开', () => {
    const store = useScheduleStore()
    store.addCustomEvent({ label: '社团活动', day: 3, sections: [9, 10, 12], weeks: [1, 2] })

    const rows = store.state.timeTableData.filter((row) => row.code.startsWith(CUSTOM_EVENT_CODE_PREFIX))
    expect(rows.map((row) => row.occupyTime)).toEqual([[9, 10], [12]])
  })

  test('切换受众只换命名空间：研究生方案独立保存，切回本科原方案不变，研究生不触发云同步钩子', () => {
    const store = useScheduleStore()
    const hook = vi.fn()
    store.setMajorInfo({ calendarId: 121, grade: 2024, major: '080901' })
    store.addCustomEvent({ label: '本科占位', day: 1, sections: [1], weeks: [1] })
    const undergradPlans = JSON.parse(JSON.stringify(store.state.plans))
    try {
      setSolidifyHook(hook)
      store.setAudience('graduate')
      expect(store.state.audience).toBe('graduate')
      expect(store.state.plans).toHaveLength(1)
      expect(store.state.plans[0].customEvents).toEqual([])
      expect(store.state.majorSelected.calendarId).toBeUndefined()
      expect(store.isMajorSelected()).toBe(false)

      // 研究生只需选学期即可排课，方案写入 pk.grad.* 且不标脏上传。
      store.setMajorInfo({ calendarId: 4503599627370619, grade: undefined, major: undefined })
      expect(store.isMajorSelected()).toBe(true)
      store.addCustomEvent({ label: '研究生占位', day: 2, sections: [3], weeks: [1] })
      const storage = (window as unknown as ReturnType<typeof makeStorage>).localStorage
      expect(JSON.parse(storage.getItem('pk.grad.plans')!)[0].customEvents[0].label).toBe('研究生占位')
      expect(JSON.parse(storage.getItem('pk.plans')!)).toEqual(undergradPlans)
      expect(hook).not.toHaveBeenCalled()
      // 云端快照入口在研究生模式下不生效。
      store.applyPlanItems([])
      expect(store.state.plans[0].customEvents[0].label).toBe('研究生占位')

      store.setAudience('undergraduate')
      expect(store.state.plans).toEqual(undergradPlans)
      expect(store.state.majorSelected).toMatchObject({ calendarId: 121, grade: 2024, major: '080901' })
      expect(JSON.parse(storage.getItem('pk.audience')!)).toBe('undergraduate')
    } finally {
      setSolidifyHook(null)
      if (store.state.audience !== 'undergraduate') store.setAudience('undergraduate')
    }
  })

  test('自定义占位事件：增删参与冲突派生', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8]))

    const event = store.addCustomEvent({ label: '有事', day: 1, sections: [3], weeks: [2, 3] })
    expect(event).not.toBeNull()
    // custom 事件进占用表并参与冲突。
    expect(store.state.occupied[2][0]).toHaveLength(2)
    const conflicts = deriveConflicts(store.state.occupied)
    const customKey = `${CUSTOM_EVENT_CODE_PREFIX}${event!.id}`
    expect(conflicts.get(customKey)?.[0].code).toBe('122004.01')
    expect(conflicts.get('122004')?.[0].code).toBe(customKey)

    // stats 的冲突计数只统计真实课程。
    expect(store.stats().conflictCount).toBe(1)

    store.removeCustomEvent(event!.id)
    expect(store.state.occupied[2][0]).toHaveLength(1)
    expect(deriveConflicts(store.state.occupied).size).toBe(0)
  })

  test('stats：门数/学分/学时/冲突数', () => {
    const store = useScheduleStore()
    // 122004：2 节 × 8 周 = 16 学时；G100：1 节 × 16 周 = 16 学时。
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3, 4], [1, 8])], 4))
    store.stageCourse(makeDetail('122004.01', 1, [3, 4], [1, 8]))

    store.setClickedCourseInfo({ courseCode: 'G100', courseName: '通识' })
    store.pushStagedCourse(makeStaged('G100', [makeDetail('G100.01', 2, [5], [1, 16])], 2))
    store.stageCourse(makeDetail('G100.01', 2, [5], [1, 16]))

    // 未排课的课程不计入门数。
    store.pushStagedCourse(makeStaged('G200', [makeDetail('G200.01', 3, [1], [1, 16])], 1))

    const summary = store.stats()
    expect(summary.courseCount).toBe(2)
    expect(summary.totalCredit).toBe(6)
    expect(summary.totalHours).toBe(32)
    expect(summary.conflictCount).toBe(0)
  })

  test('popStagedCourse 从备选/已选/课表/占用四处移除课程', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3, 4], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3, 4], [1, 8]))
    store.saveSelectedCourses()

    store.popStagedCourse('122004')

    expect(store.state.commonLists.stagedCourses).toEqual([])
    expect(store.state.commonLists.selectedCourses).toEqual([])
    expect(store.state.timeTableData).toEqual([])
    expect(store.state.occupied[2][0]).toEqual([])
  })

  test('研究生班号不以课号开头：按课程自带班级列表归属，可选班、保存、清除与退课', () => {
    const store = useScheduleStore()
    const detail = { ...makeDetail('2000182006201', 1, [3], [1, 8]), arrangementInfo: [] }
    store.setClickedCourseInfo({ courseCode: 'CCE6317', courseName: '地质工程数值分析方法' })
    store.pushStagedCourse(makeStaged('CCE6317', [detail]))
    store.stageCourse(store.state.commonLists.stagedCourses[0].courseDetail[0])

    expect(store.state.commonLists.stagedCourses[0].status).toBe(1)
    store.saveSelectedCourses()
    expect(store.state.commonLists.selectedCourses).toEqual(['2000182006201'])

    store.clearStagedCourseClass('CCE6317')
    expect(store.state.commonLists.selectedCourses).toEqual([])
    expect(store.state.commonLists.stagedCourses[0].status).toBe(0)

    store.stageCourse(store.state.commonLists.stagedCourses[0].courseDetail[0])
    store.saveSelectedCourses()
    store.popStagedCourse('2000182006201')
    expect(store.state.commonLists.stagedCourses).toEqual([])
    expect(store.state.commonLists.selectedCourses).toEqual([])
  })

  test('学分只按入表课程的首个性质计算，切换方案时独立重算', () => {
    const store = useScheduleStore()
    store.setMajorInfo({ calendarId: 119, grade: 2024, major: '123' })
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse({
      ...makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])], 4),
      courseNature: ['通识必修', '专业必修'],
      courseDetail: [{ ...makeDetail('122004.01', 1, [3], [1, 8]), isExclusive: true }],
    })
    store.stageCourse({ ...makeDetail('122004.01', 1, [3], [1, 8]), isExclusive: true })

    store.setClickedCourseInfo({ courseCode: 'G100', courseName: '通识' })
    store.pushStagedCourse({
      ...makeStaged('G100', [makeDetail('G100.01', 2, [3], [1, 8])], 2),
      courseType: '选',
      courseNature: ['专业必修'],
    })
    store.stageCourse(makeDetail('G100.01', 2, [3], [1, 8]))

    store.pushStagedCourse(makeStaged('WAIT', [makeDetail('WAIT.01', 3, [2], [1, 8])], 8))
    const expected = { majorRequired: 2, generalRequired: 4, majorElective: 0, generalElective: 0, other: 0 }
    expect(store.stats().creditsByNature).toEqual(expected)
    store.saveSelectedCourses()
    expect(store.stats()).toMatchObject({ totalCredit: 6, courseCount: 2, creditsByNature: expected })
    const original = store.state.activePlanId
    const empty = store.createPlan()!
    store.switchPlan(empty.id)
    expect(store.stats().totalCredit).toBe(0)
    store.switchPlan(original)
    expect(store.stats().creditsByNature).toEqual(expected)
  })

  test('solidify 持久化 plans/activePlanId/weekView（不再写派生态）', () => {
    const storage = makeStorage()
    vi.stubGlobal('window', storage)
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8]))
    store.setWeekView({ week: 3, useCurrent: false })
    store.solidify()

    const plans = writtenJson(storage.localStorage.setItem, 'pk.plans')
    expect(Array.isArray(plans)).toBe(true)
    expect(plans[0].stagedCourses[0].courseCode).toBe('122004')
    // 旧派生态键不再写入。
    const writtenKeys = storage.localStorage.setItem.mock.calls.map((call) => call[0])
    expect(writtenKeys).not.toContain('pk.occupied')
    expect(writtenKeys).not.toContain('pk.timeTableData')
    // weekView 持久化。
    const weekView = writtenJson(storage.localStorage.setItem, 'pk.weekView')
    expect(weekView).toEqual({ week: 3, useCurrent: false })
  })

  test('applySyncToAllPlans 保留各方案班级状态', () => {
    const store = useScheduleStore()
    const first = store.state.plans[0]
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8])) // status=1

    const second = store.createPlan()!
    store.switchPlan(second.id)
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))

    // 同步返回同课号新详情（班级相同时）。
    store.applySyncToAllPlans({
      '122004': [{ ...makeDetail('122004.01', 1, [5], [1, 8]), status: 0 }],
    })

    const firstPlan = store.state.plans.find((plan) => plan.id === first.id)!
    const secondPlan = store.state.plans.find((plan) => plan.id === second.id)!
    // 方案一保留排课状态（status=1），方案二未排（status=0）。
    expect(firstPlan.stagedCourses[0].courseDetail[0].status).toBe(1)
    expect(secondPlan.stagedCourses[0].courseDetail[0].status).toBe(0)
    // 新时间生效。
    expect(firstPlan.stagedCourses[0].courseDetail[0].arrangementInfo[0].occupyTime).toEqual([5])
  })

  test('同课换班按班级课号精确替换：旧班不复活', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(
      makeStaged('122004', [
        makeDetail('122004.01', 1, [3, 4], [1, 8]),
        makeDetail('122004.02', 1, [5, 6], [1, 8]),
      ]),
    )

    store.stageCourse(makeDetail('122004.01', 1, [3, 4], [1, 8]))
    store.stageCourse(makeDetail('122004.02', 1, [5, 6], [1, 8]))

    const details = store.state.commonLists.stagedCourses[0].courseDetail
    expect(details[0].status).toBe(0)
    expect(details[1].status).toBe(1)

    // 切走再切回（触发纯重建）：只有新班在表。
    const other = store.createPlan()!
    store.switchPlan(other.id)
    store.switchPlan(store.state.plans.find((plan) => plan.stagedCourses.length > 0)!.id)
    expect(store.state.timeTableData.map((row) => row.code)).toEqual(['122004.02'])
  })

  test('syncLatestData 仅推进同步时间：课程与自定义占位保留', () => {
    const store = useScheduleStore()
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.stageCourse(makeDetail('122004.01', 1, [3], [1, 8]))
    store.addCustomEvent({ label: '有事', day: 2, sections: [3], weeks: [1, 2] })

    store.setLatestUpdateTime('2026-08-30T00:00:00Z')
    store.syncLatestData()

    expect(store.state.updateTime).toBe('2026-08-30T00:00:00Z')
    expect(store.state.flags.isDataOutdated).toBe(false)
    expect(store.state.plans[0].stagedCourses).toHaveLength(1)
    expect(store.state.plans[0].customEvents).toHaveLength(1)
    // 课表行 = 1 门课程 + 1 个占位事件（各一行），全部保留。
    expect(store.state.timeTableData).toHaveLength(2)
  })

  test('getCourseBaseCode 兼容两种班号格式', () => {
    expect(getCourseBaseCode('122004.01')).toBe('122004')
    expect(getCourseBaseCode('12200401')).toBe('122004')
  })

  test('applyPlanItems 保留激活方案中仍存在课程的 clickedCourseInfo 且不自增 remoteRevision', () => {
    const store = useScheduleStore()
    const plan = store.state.plans[0]
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    const prevRevision = store.state.remoteRevision ?? 0

    // 云端下发同一方案更新（课程仍在激活方案中，例如另一门课新增或同课状态更新）。
    const updatedPlan = {
      ...JSON.parse(JSON.stringify(plan)),
      stagedCourses: [
        makeStaged('122004', [{ ...makeDetail('122004.01', 1, [3], [1, 8]), status: 1 }]),
        makeStaged('122005', [makeDetail('122005.01', 2, [5], [1, 8])]),
      ],
    }
    store.applyPlanItems([updatedPlan])

    expect(store.state.clickedCourseInfo).toEqual({ courseCode: '122004', courseName: '高数' })
    expect(store.state.remoteRevision ?? 0).toBe(prevRevision)
    expect(store.state.commonLists.stagedCourses.map((c) => c.courseCode)).toEqual([
      '122004',
      '122005',
    ])
  })

  test('applyPlanItems 在当前课程被移除或激活方案被删除时清空 clickedCourseInfo', () => {
    const store = useScheduleStore()
    const plan = store.state.plans[0]
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })

    // 同一方案中移除了正在查看的课程 → 清空悬空上下文。
    store.applyPlanItems([{ ...JSON.parse(JSON.stringify(plan)), stagedCourses: [] }])
    expect(store.state.clickedCourseInfo.courseCode).toBe('')

    // 激活方案本身被远端删除并回退到另一方案 → 即使另一方案含同课号也应清空。
    const otherPlan = {
      ...JSON.parse(JSON.stringify(plan)),
      id: 'plan_other',
      stagedCourses: [makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])])],
    }
    store.pushStagedCourse(makeStaged('122004', [makeDetail('122004.01', 1, [3], [1, 8])]))
    store.setClickedCourseInfo({ courseCode: '122004', courseName: '高数' })
    store.applyPlanItems([otherPlan])
    expect(store.state.activePlanId).toBe('plan_other')
    expect(store.state.clickedCourseInfo.courseCode).toBe('')
  })
})

describe('周次工具', () => {
  test('currentWeekForDate 计算与边界', () => {
    // 2025-09-08 是周一。
    expect(currentWeekForDate('2025-09-08', new Date('2025-09-08T10:00:00'))).toBe(1)
    expect(currentWeekForDate('2025-09-08', new Date('2025-09-14T23:59:59'))).toBe(1)
    expect(currentWeekForDate('2025-09-08', new Date('2025-09-15T00:00:00'))).toBe(2)
    expect(currentWeekForDate('2025-09-08', new Date('2025-12-28T00:00:00'))).toBe(16)
    // 超出 16 周支持范围：学期外返回 null（不夹取，避免学期结束后永远停在第 16 周）。
    expect(currentWeekForDate('2025-09-08', new Date('2026-06-01T00:00:00'))).toBeNull()
    // 学期前：null。
    expect(currentWeekForDate('2025-09-08', new Date('2025-09-01T00:00:00'))).toBeNull()
    // endDate：学期最后一天仍算校内（含当日），次日为 null。
    expect(currentWeekForDate('2025-09-08', new Date('2025-12-28T10:00:00'), '2025-12-28')).toBe(16)
    expect(currentWeekForDate('2025-09-08', new Date('2025-12-29T00:00:00'), '2025-12-28')).toBeNull()
    // 非法日期：null。
    expect(currentWeekForDate('not-a-date')).toBeNull()
  })

  test('formatWeeksText 区间与枚举', () => {
    expect(formatWeeksText([1, 2, 3, 4])).toBe('1-4')
    expect(formatWeeksText([1, 3, 5, 7])).toBe('1,3,5,7')
    expect(formatWeeksText([2])).toBe('2')
    expect(formatWeeksText([1, 2, 3, 5, 6, 9])).toBe('1-3,5-6,9')
    expect(formatWeeksText([])).toBe('')
    expect(formatWeeksText(undefined)).toBe('')
  })
})

describe('deriveConflicts 判据一致性', () => {
  const arr = (day: number, week: number[]): PkArrangement => ({
    arrangementText: '',
    occupyDay: day,
    occupyTime: [3],
    occupyWeek: week,
    occupyRoom: '',
    teacherAndCode: '',
  })

  test('同格多课按周次交集互标，同课不标', () => {
    let occupied = createEmptyOccupied()
    occupied = insertOccupied(occupied, [arr(1, [1, 2])], '122004.01', '高数')
    occupied = insertOccupied(occupied, [arr(1, [2, 3])], '122005.01', '英语')
    // 122006 周次与另两门不重叠 → 不参与冲突。
    occupied = insertOccupied(occupied, [arr(1, [5])], '122006.01', '体育')
    const conflicts = deriveConflicts(occupied)
    expect(conflicts.size).toBe(2)
    expect(conflicts.get('122004')?.map((item) => item.code)).toEqual(['122005.01'])
    expect(conflicts.get('122005')?.map((item) => item.code)).toEqual(['122004.01'])
    expect(conflicts.has('122006')).toBe(false)
  })

  test('conflictBaseOf：custom 原样、真实课号归一到基础课号', () => {
    expect(conflictBaseOf('122004.01')).toBe('122004')
    expect(conflictBaseOf('12200401')).toBe('122004')
    expect(conflictBaseOf(`${CUSTOM_EVENT_CODE_PREFIX}evt_1`)).toBe(`${CUSTOM_EVENT_CODE_PREFIX}evt_1`)
  })

  test('custom 伪课号不被 getCourseBaseCode 误裁', () => {
    let occupied = createEmptyOccupied()
    occupied = insertOccupied(occupied, [arr(2, [1])], `${CUSTOM_EVENT_CODE_PREFIX}evt_1`, '有事')
    occupied = insertOccupied(occupied, [arr(2, [1])], '122004.01', '高数')
    const conflicts = deriveConflicts(occupied)
    expect(conflicts.get(`${CUSTOM_EVENT_CODE_PREFIX}evt_1`)?.[0].code).toBe('122004.01')
    expect(conflicts.get('122004')?.[0].code).toBe(`${CUSTOM_EVENT_CODE_PREFIX}evt_1`)
  })
})
