// 排课器组合式 store（模块级单例）—— v2 多方案 + 容忍式冲突。
//
// 数据模型（对齐 USTC 排课器交互模型）：
// - `pk.plans`（PkPlan[]）+ `pk.activePlanId` 是课程数据的唯一持久化来源；每套方案
//   独立持有已选/备选课程（stagedCourses/selectedCourses）与自定义占位事件。
// - `occupied` / `timeTableData` 不再持久化：由 rebuildScheduleFromStaged 从方案数据
//   派生（加载/切换方案/同步/增删课程时重建），压缩 localStorage 占用。
// - v1 迁移：存在旧键（pk.stagedCourses / pk.selectedCourses）且无 pk.plans 时，
//   包装为单个「方案一」并激活；旧键只读不删（回滚到旧版本仍读到迁移前快照）。
// - 冲突语义（容忍式）：stageCourse 总是入表，返回入表前的冲突列表由 UI 标注
//   （课表 ⚠ / 列表红标 / 统计计数共用 deriveConflicts 同一判据），不再弹窗阻断。
// - 学期/年级/专业任一变更清空所有方案（防跨学期污染，沿用上游语义）。
// - 云同步（#537）：`pk.syncedAt` 存服务端权威时钟；solidify 尾部钩子由
//   useScheduleSync 注入（本地方案变更 → 标脏 + 防抖上传），applyRemoteSnapshot
//   在 applyingRemote 守卫下整包采用云端快照（不触发回灌上传）。
// - 受众（本科/研究生）：研究生方案存于独立命名空间 pk.grad.*，切换受众只换命名空间，
//   不改另一受众的方案；研究生方案只存本机，solidify 不触发云同步钩子，
//   云端快照入口在研究生模式下不生效（页面切换前先停止同步，见 SchedulePage）。

import { reactive } from 'vue'
import { i18n } from '@/runtime/i18n'
import {
  createEmptyOccupied,
  deriveConflicts,
  findConflicts,
  getCourseBaseCode,
  CUSTOM_EVENT_CODE_PREFIX,
  insertOccupied,
  classBelongsTo,
  findCourseOfClass,
  isClassOfCourse,
  isSameCourse,
  type PkConflictItem,
} from '@/site/utils/pkConflict'
import { creditStatsByNature, type CreditsByNature } from '@/site/utils/pkCredits'
import { MAX_WEEK, maxRowsForCalendar } from '@/site/utils/pkArrange'
import { type SectionTime } from '@/site/utils/sectionTimes'
import type {
  PkArrangement,
  PkAudience,
  PkCalendar,
  PkClickedCourse,
  PkCourse,
  PkCourseDetail,
  PkCourseOnTable,
  PkCustomEvent,
  PkMajorSelection,
  PkOccupyCell,
  PkOptionalType,
  PkPlan,
  PkStagedCourse,
  PkTeacher,
  PkWeekView,
} from '@/site/types/pk'

/** 配置区折叠记忆键：store 与 ScheduleConfigSection 共用，改名会静默破坏持久化。 */
export const CONFIG_COLLAPSED_STORAGE_KEY = 'goose:scheduleConfigCollapsed'

/** 当前受众（设备偏好，不随方案同步）。 */
const AUDIENCE_STORAGE_KEY = 'pk.audience'
/** 研究生方案命名空间前缀：与本科键并存，互不覆盖。 */
const GRADUATE_KEY_PREFIX = 'pk.grad.'
type AudienceScopedKey = 'majorSelected' | 'plans' | 'activePlanId' | 'weekView'

/** localStorage 键（带 pk. 前缀避免与论坛其他状态冲突）。 */
const STORAGE_KEYS = {
  majorSelected: 'pk.majorSelected',
  /** v1 旧键（只读迁移源，不再写入；回滚兼容）。 */
  legacyStagedCourses: 'pk.stagedCourses',
  legacySelectedCourses: 'pk.selectedCourses',
  /** v2 键。 */
  plans: 'pk.plans',
  activePlanId: 'pk.activePlanId',
  weekView: 'pk.weekView',
  updateTime: 'pk.updateTime',
  /** 云同步时钟（服务端权威 updatedAt；useScheduleSync 读写，#537）。 */
  syncedAt: 'pk.syncedAt',
  configCollapsed: CONFIG_COLLAPSED_STORAGE_KEY,
} as const

function writeStorage(key: string, value: unknown): boolean {
  try {
    window.localStorage.setItem(key, JSON.stringify(value))
    return true
  } catch {
    // Restricted or full storage must not advance the synchronization clock.
    return false
  }
}

function readStorage(key: string): string | null {
  try {
    return window.localStorage.getItem(key)
  } catch {
    return null
  }
}

export const COURSE_STATUS = {
  UNSELECTED: 0,
  STAGED: 1,
  SELECTED: 2,
} as const

/** 方案数量上限：防无限创建拖垮 localStorage；达到上限时 UI 禁用「新增方案」。 */
export const MAX_PLANS = 10

interface CommonLists {
  /** 必修课（按年级分组展示） */
  compulsoryCourses: PkCourse[]
  optionalTypes: PkOptionalType[]
  /** 选修课（按类型分组） */
  optionalCourses: PkCourse[]
  searchCourses: PkCourse[]
  /** 备选课程池（当前激活方案的镜像，与 plan.stagedCourses 同引用） */
  stagedCourses: PkStagedCourse[]
  /** 已选班级课号（当前激活方案的镜像，与 plan.selectedCourses 同引用） */
  selectedCourses: string[]
}

interface ScheduleState {
  audience: PkAudience
  majorSelected: PkMajorSelection
  remoteRevision?: number
  plans: PkPlan[]
  activePlanId: string
  /** 侧边栏配置区域（方案条+专业选择器）折叠记忆状态 */
  isConfigCollapsed: boolean
  commonLists: CommonLists
  clickedCourseInfo: PkClickedCourse
  /** 派生态：由激活方案重建（不持久化）。 */
  occupied: PkOccupyCell[][][]
  timeTableData: PkCourseOnTable[]
  weekView: PkWeekView
  /** 节次作息覆盖（后台设置下发；空数组 = 全默认，不持久化）。 */
  sectionTimeOverrides: SectionTime[]
  /** 学期字典（含起止日期；会话缓存不持久化，MajorSelector 加载后写入）。 */
  calendars: PkCalendar[]
  flags: {
    majorNotChanged: boolean
    isDataOutdated: boolean
  }
  updateTime: string
  latestUpdateTime: string
}

function createEmptyCommonLists(): CommonLists {
  return {
    compulsoryCourses: [],
    optionalTypes: [],
    optionalCourses: [],
    searchCourses: [],
    stagedCourses: [],
    selectedCourses: [],
  }
}

function readAudience(): PkAudience {
  return safeParseJson(readStorage(AUDIENCE_STORAGE_KEY)) === 'graduate' ? 'graduate' : 'undergraduate'
}

function createInitialState(): ScheduleState {
  const plan = createEmptyPlan()
  return {
    audience: readAudience(),
    majorSelected: { calendarId: undefined, grade: undefined, major: undefined },
    plans: [plan],
    activePlanId: plan.id,
    isConfigCollapsed: readStorage(STORAGE_KEYS.configCollapsed) === '1',
    commonLists: createEmptyCommonLists(),
    clickedCourseInfo: { courseCode: '', courseName: '', teacherCode: '', teacherName: '' },
    occupied: createEmptyOccupied(),
    timeTableData: [],
    weekView: { week: null, useCurrent: false },
    sectionTimeOverrides: [],
    calendars: [],
    flags: { majorNotChanged: false, isDataOutdated: false },
    updateTime: '',
    latestUpdateTime: '',
  }
}

// ---- id 生成 ----

function genId(prefix: string): string {
  const bytes = crypto.getRandomValues(new Uint8Array(16))
  return `${prefix}_${Array.from(bytes, b => b.toString(16).padStart(2, '0')).join('')}`
}

/** 从默认方案名（「方案 {n}」）或自动恢复方案名（「[本地自动恢复]方案 {n}」）提取序号；
 *  自定义名/旧数据不匹配时返回 0。两类模板统一取最大值，恢复方案克隆才能接续
 *  云端已有的恢复方案序号，避免重合并时序号回卷撞名（#571 review）。 */
function planNameIndex(name: string): number {
  const indexFrom = (template: string): number => {
    const [prefix, suffix] = template.split('{n}')
    if (!name.startsWith(prefix) || !name.endsWith(suffix)) return 0
    const digits = name.slice(prefix.length, name.length - suffix.length)
    return /^\d+$/.test(digits) ? Number(digits) : 0
  }
  return Math.max(
    indexFrom(i18n.global.t('schedule.planDefaultName', { n: '{n}' })),
    indexFrom(i18n.global.t('schedule.planAutoRestoreName', { n: '{n}' })),
  )
}

/**
 * 推导下一个方案名：取现存方案序号最大值 +1（无匹配序号时从 1 开始）。
 * plans 传「保留后」的方案集合：删最后一个时传空数组 → 新方案回到「方案 1」，
 * 避免历史实现「方案数 +1」在删除后持续自增，以及删除中间方案后与现存方案重名。
 */
function nextPlanName(plans: PkPlan[] = state.plans): string {
  let max = 0
  for (const plan of plans) {
    const index = planNameIndex(plan.name)
    if (index > max) max = index
  }
  return i18n.global.t('schedule.planDefaultName', { n: max + 1 })
}

function createEmptyPlan(name?: string): PkPlan {
  return {
    id: genId('plan'),
    name: name ?? i18n.global.t('schedule.planDefaultName', { n: 1 }),
    createdAt: Date.now(),
    stagedCourses: [],
    selectedCourses: [],
    customEvents: [],
  }
}

// ---- sanitize（损坏即清理/回退）----

function safeParseJson<T = unknown>(value: string | null): T | undefined {
  if (!value) return undefined
  try {
    return JSON.parse(value) as T
  } catch {
    return undefined
  }
}

function ensureArray<T = unknown>(value: unknown): T[] {
  return Array.isArray(value) ? (value as T[]) : []
}

function normalizeStringList(value: unknown): string[] {
  if (typeof value === 'string') {
    const trimmed = value.trim()
    if (!trimmed || trimmed === '[]' || trimmed === '[""]') return []
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      const parsed = safeParseJson<unknown>(trimmed)
      if (parsed !== undefined) return normalizeStringList(parsed)
    }
    return trimmed.split(',').map((item) => item.trim()).filter(Boolean)
  }
  if (Array.isArray(value)) {
    return value.flatMap((item) => normalizeStringList(item)).map((item) => item.trim()).filter(Boolean)
  }
  return []
}

function normalizeCredit(value: unknown): number {
  const n = typeof value === 'number' ? value : typeof value === 'string' ? Number(value.trim()) : NaN
  return Number.isFinite(n) ? n : 0
}

function sanitizeTeachers(raw: unknown): PkTeacher[] {
  return ensureArray<Record<string, unknown>>(raw)
    .map((item) => ({
      teacherName: typeof item?.teacherName === 'string' ? item.teacherName : '',
      teacherCode: typeof item?.teacherCode === 'string' ? item.teacherCode : '',
    }))
    .filter((item) => item.teacherName || item.teacherCode)
}

function sanitizeArrangementInfo(raw: unknown): PkArrangement[] {
  return ensureArray<Record<string, unknown>>(raw)
    .map((item) => ({
      arrangementText: typeof item?.arrangementText === 'string' ? item.arrangementText : '',
      occupyDay: typeof item?.occupyDay === 'number' ? item.occupyDay : 0,
      occupyTime: ensureArray<number>(item?.occupyTime).filter(
        (slot) => typeof slot === 'number' && slot >= 1 && slot <= 12,
      ),
      occupyWeek: ensureArray<number>(item?.occupyWeek).filter(
        (week) => typeof week === 'number' && week >= 1 && week <= MAX_WEEK,
      ),
      occupyRoom: typeof item?.occupyRoom === 'string' ? item.occupyRoom : '',
      teacherAndCode: typeof item?.teacherAndCode === 'string' ? item.teacherAndCode : '',
    }))
    .filter((item) => item.occupyDay >= 1 && item.occupyDay <= 7 && item.occupyTime.length > 0)
}

function sanitizeCourseDetail(raw: unknown): PkCourseDetail[] {
  return ensureArray<Record<string, unknown>>(raw)
    .map((detail) => ({
      arrangementInfo: sanitizeArrangementInfo(detail?.arrangementInfo),
      campus: normalizeStringList(detail?.campus).join('、'),
      code: typeof detail?.code === 'string' ? detail.code : '',
      teachingClassId: typeof detail?.teachingClassId === 'number' ? detail.teachingClassId : undefined,
      isExclusive: typeof detail?.isExclusive === 'boolean' ? detail.isExclusive : undefined,
      status: typeof detail?.status === 'number' ? detail.status : 0,
      teachers: sanitizeTeachers(detail?.teachers),
      teachingLanguage: typeof detail?.teachingLanguage === 'string' ? detail.teachingLanguage : '',
    }))
    .filter((detail) => detail.code)
}

function sanitizeMajorSelected(value: unknown): PkMajorSelection {
  const input = value && typeof value === 'object' ? (value as Record<string, unknown>) : {}
  return {
    calendarId: typeof input.calendarId === 'number' ? input.calendarId : undefined,
    grade: typeof input.grade === 'number' ? input.grade : undefined,
    major: typeof input.major === 'string' ? input.major : undefined,
    majorName: typeof input.majorName === 'string' ? input.majorName : undefined,
  }
}

function sanitizeStagedCourse(raw: unknown): PkStagedCourse {
  const input = raw && typeof raw === 'object' ? (raw as Record<string, unknown>) : {}
  const status = typeof input.status === 'number' ? input.status : COURSE_STATUS.UNSELECTED
  return {
    courseCode: typeof input.courseCode === 'string' ? input.courseCode : '',
    courseName: typeof input.courseName === 'string' ? input.courseName : '',
    courseNameReserved: typeof input.courseNameReserved === 'string' ? input.courseNameReserved : '',
    credit: normalizeCredit(input.credit),
    courseType: typeof input.courseType === 'string' ? input.courseType : '',
    courseNature: normalizeStringList(input.courseNature),
    // 旧方案清除教学班后可能仍带有上次选班的教师。
    teacher: status === COURSE_STATUS.UNSELECTED ? [] : sanitizeTeachers(input.teacher),
    status,
    courseDetail: sanitizeCourseDetail(input.courseDetail),
  }
}


function sanitizeCustomEvent(raw: unknown): PkCustomEvent {
  const input = raw && typeof raw === 'object' ? (raw as Record<string, unknown>) : {}
  return {
    id: typeof input.id === 'string' ? input.id : genId('evt'),
    label:
      typeof input.label === 'string' && input.label.trim()
        ? input.label.trim()
        : i18n.global.t('schedule.customEventDefaultLabel'),
    day: typeof input.day === 'number' && input.day >= 1 && input.day <= 7 ? input.day : 0,
    sections: [...new Set(ensureArray<number>(input.sections))]
      .filter((sec) => typeof sec === 'number' && sec >= 1 && sec <= 12)
      .sort((a, b) => a - b),
    weeks: [...new Set(ensureArray<number>(input.weeks))]
      .filter((week) => typeof week === 'number' && week >= 1 && week <= MAX_WEEK)
      .sort((a, b) => a - b),
  }
}

function sanitizePlan(raw: unknown): PkPlan {
  const input = raw && typeof raw === 'object' ? (raw as Record<string, unknown>) : {}
  const plan: PkPlan = {
    id: typeof input.id === 'string' && input.id ? input.id : genId('plan'),
    name: typeof input.name === 'string' && input.name.trim() ? input.name.trim() : i18n.global.t('schedule.planDefaultName', { n: 1 }),
    createdAt: typeof input.createdAt === 'number' ? input.createdAt : Date.now(),
    stagedCourses: ensureArray<unknown>(input.stagedCourses).map(sanitizeStagedCourse).filter((c) => c.courseCode),
    selectedCourses: ensureArray<unknown>(input.selectedCourses).filter((item): item is string => typeof item === 'string'),
    customEvents: ensureArray<unknown>(input.customEvents).map(sanitizeCustomEvent).filter((ev) => ev.day >= 1 && ev.sections.length > 0),
  }
  return plan
}

function sanitizeWeekView(raw: unknown): PkWeekView | undefined {
  if (!raw || typeof raw !== 'object') return undefined
  const input = raw as Record<string, unknown>
  const week =
    input.week === null
      ? null
      : typeof input.week === 'number' && input.week >= 1 && input.week <= MAX_WEEK
        ? Math.floor(input.week)
        : null
  return { week, useCurrent: input.useCurrent === true }
}

function sanitizeOptionalTypes(raw: unknown): PkOptionalType[] {
  return ensureArray<Record<string, unknown>>(raw)
    .map((item) => ({
      courseLabelId: typeof item?.courseLabelId === 'number' ? item.courseLabelId : 0,
      courseLabelName: typeof item?.courseLabelName === 'string' ? item.courseLabelName : '',
    }))
    .filter((item) => item.courseLabelId > 0 && item.courseLabelName)
}

function sanitizeCourseCollection(raw: unknown): PkCourse[] {
  return ensureArray<Record<string, unknown>>(raw)
    .map((item) => ({
      ...item,
      courseCode: typeof item?.courseCode === 'string' ? item.courseCode : '',
      courseName: typeof item?.courseName === 'string' ? item.courseName : '',
      courseNameReserved: typeof item?.courseNameReserved === 'string' ? item.courseNameReserved : '',
      courseType: typeof item?.courseType === 'string' ? item.courseType : '',
      faculty: typeof item?.faculty === 'string' ? item.faculty : '',
      credit: normalizeCredit(item?.credit),
      courseNature: normalizeStringList(item?.courseNature),
      campus: normalizeStringList(item?.campus),
      status: typeof item?.status === 'number' ? item.status : 0,
      teacher: normalizeStringList(item?.teacher),
      grade: typeof item?.grade === 'number' ? item.grade : undefined,
      courseDetail: sanitizeCourseDetail(item?.courseDetail),
    }))
    .filter((item) => item.courseCode || item.courseDetail.length > 0)
}

// ---- 派生重建（v2 核心：occupied/timeTableData 由方案数据重建）----

export interface RebuiltSchedule {
  occupied: PkOccupyCell[][][]
  timeTableData: PkCourseOnTable[]
}

/** 自定义占位事件在课表中的展示行：连续节次合并为一块（如第 9-10 节一张卡片），
 *  不连续的节次各自成块。 */
function customEventTableRows(event: PkCustomEvent): PkCourseOnTable[] {
  const code = `${CUSTOM_EVENT_CODE_PREFIX}${event.id}`
  const runs: number[][] = []
  for (const section of event.sections) {
    const run = runs[runs.length - 1]
    if (run && section === run[run.length - 1] + 1) run.push(section)
    else runs.push([section])
  }
  return runs.map((occupyTime) => ({
    showText: event.label,
    courseName: event.label,
    code,
    occupyTime,
    occupyDay: event.day,
    occupyWeek: [...event.weeks],
  }))
}

function customEventArrangements(event: PkCustomEvent): PkArrangement[] {
  return [
    {
      arrangementText: '',
      occupyDay: event.day,
      occupyTime: [...event.sections],
      occupyWeek: [...event.weeks],
      occupyRoom: '',
      teacherAndCode: '',
    },
  ]
}

/**
 * 从方案数据（备选课程 + 自定义占位）重建占用表与课表行。
 * 纯函数：迁移自 v1 applySyncedCourses 的重建逻辑并泛化到任意方案。
 */
export function rebuildScheduleFromStaged(
  staged: PkStagedCourse[],
  customEvents: PkCustomEvent[],
): RebuiltSchedule {
  let occupied = createEmptyOccupied()
  const timeTableData: PkCourseOnTable[] = []

  for (const course of staged) {
    for (const detail of course.courseDetail) {
      if (detail.status !== COURSE_STATUS.STAGED && detail.status !== COURSE_STATUS.SELECTED) continue
      for (const arrangement of detail.arrangementInfo) {
        timeTableData.push({
          showText: `${arrangement.teacherAndCode} ${course.courseNameReserved}(${detail.code}) ${arrangement.arrangementText}`,
          courseName: course.courseNameReserved || course.courseName,
          code: detail.code,
          occupyTime: [...arrangement.occupyTime],
          occupyDay: arrangement.occupyDay,
          occupyWeek: [...arrangement.occupyWeek],
          teacherAndCode: arrangement.teacherAndCode,
          arrangementText: arrangement.arrangementText,
          occupyRoom: arrangement.occupyRoom,
        })
      }
      occupied = insertOccupied(occupied, detail.arrangementInfo, detail.code, course.courseNameReserved || course.courseName)
    }
  }

  for (const event of customEvents) {
    const code = `${CUSTOM_EVENT_CODE_PREFIX}${event.id}`
    timeTableData.push(...customEventTableRows(event))
    occupied = insertOccupied(occupied, customEventArrangements(event), code, event.label)
  }

  return { occupied, timeTableData }
}

// ---- 模块级单例 ----

const state = reactive<ScheduleState>(createInitialState())

/** solidify 尾部钩子（useScheduleSync 注入：本地方案变更 → 标脏 + 防抖上传）。
 *  store 不直接依赖网络层；未注入（未登录/未进排课页）时零开销。 */
type SolidifyHook = () => void
let solidifyHook: SolidifyHook | null = null

/** 注入/移除 solidify 尾部钩子（传 null 移除；useScheduleSync 登出时调用）。 */
export function setSolidifyHook(hook: SolidifyHook | null): void {
  solidifyHook = hook
}

/** 整包采用云端快照期间为 true：抑制 solidify 尾部钩子（防「采用云端 → 回灌上传」）。 */
let applyingRemote = false
let lastSyncPayload = ''

/** 受众作用域键：研究生写入 pk.grad.*，本科沿用原键（兼容已有数据与云同步）。 */
function scopedKey(key: AudienceScopedKey): string {
  return state.audience === 'graduate' ? `${GRADUATE_KEY_PREFIX}${key}` : STORAGE_KEYS[key]
}

function readTimeTableRows(): number {
  return maxRowsForCalendar(state.majorSelected.calendarId)
}

// ---- 方案操作（内部）----

function activePlan(): PkPlan {
  const plan = state.plans.find((item) => item.id === state.activePlanId)
  if (plan) return plan
  return state.plans[0] ?? createEmptyPlan()
}

/** 把激活方案的课程数据镜像到 commonLists（同引用），并重建派生态。 */
function syncActiveView(): void {
  const plan = activePlan()
  state.commonLists.stagedCourses = plan.stagedCourses
  state.commonLists.selectedCourses = plan.selectedCourses
  const rebuilt = rebuildScheduleFromStaged(plan.stagedCourses, plan.customEvents)
  state.occupied = rebuilt.occupied
  state.timeTableData = rebuilt.timeTableData
}

/** 从课表/占用/已选中移除一门课（按班级课号；作用于激活方案）。 */
function removeCourseFromSchedule(classCode: string): void {
  const plan = activePlan()
  const input = String(classCode ?? '').trim()
  // 入参可能是基础课号（退课按 courseCode 传入，如 '122004'）或班级课号
  // （'122004.01' / '12200401'）。getCourseBaseCode 对无点号的基础课号会误裁
  // 后两位（'122004'→'1220'），故先与备选课程精确匹配，命中即为完整基础课号。
  const course = plan.stagedCourses.find((item) => item.courseCode === input)
    ?? findCourseOfClass(plan.stagedCourses, input)
  const base = course?.courseCode ?? getCourseBaseCode(input)
  plan.stagedCourses = plan.stagedCourses.filter((item) => item.courseCode !== base)
  state.commonLists.stagedCourses = plan.stagedCourses
  plan.selectedCourses = plan.selectedCourses.filter((code) =>
    !(course ? classBelongsTo(code, course) : isClassOfCourse(code, base)))
  state.commonLists.selectedCourses = plan.selectedCourses
  syncActiveView()
}

/** 追加课程到课表（同基础课号先替换，再入表、更新占用与备选状态）。 */
function appendToTimeTable(payload: PkCourseDetail): void {
  const plan = activePlan()
  const sameCodeCourse = state.timeTableData.find((course) => isSameCourse(course.code, payload.code))

  // 规定相同课号的课只能有一个：先移除旧的。
  if (sameCodeCourse) {
    state.timeTableData = state.timeTableData.filter((course) => !isSameCourse(course.code, payload.code))
    state.occupied = deleteOccupedByCode(state.occupied, sameCodeCourse.code)
    const staged = findCourseOfClass(plan.stagedCourses, payload.code)
    if (staged) {
      const oldDetail = staged.courseDetail.find((detail) => detail.code === sameCodeCourse.code)
      if (oldDetail) {
        // 旧班若已保存（status=2），从已选列表移除，避免导出残留旧班时间。
        if (oldDetail.status === COURSE_STATUS.SELECTED) {
          plan.selectedCourses = plan.selectedCourses.filter((code) => code !== oldDetail.code)
          state.commonLists.selectedCourses = plan.selectedCourses
        }
        oldDetail.status = COURSE_STATUS.UNSELECTED
      }
    }
  }

  for (const arrangement of payload.arrangementInfo) {
    state.timeTableData.push({
      showText: `${arrangement.teacherAndCode} ${state.clickedCourseInfo.courseName}(${payload.code}) ${arrangement.arrangementText}`,
      courseName: state.clickedCourseInfo.courseName,
      code: payload.code,
      occupyTime: [...arrangement.occupyTime],
      occupyDay: arrangement.occupyDay,
      occupyWeek: [...arrangement.occupyWeek],
      teacherAndCode: arrangement.teacherAndCode,
      arrangementText: arrangement.arrangementText,
      occupyRoom: arrangement.occupyRoom,
    })
  }

  state.occupied = insertOccupied(
    state.occupied,
    payload.arrangementInfo,
    payload.code,
    state.clickedCourseInfo.courseName,
  )

  payload.status = COURSE_STATUS.STAGED
  const stagedCourse = findCourseOfClass(plan.stagedCourses, payload.code)
  if (stagedCourse) {
    stagedCourse.status = COURSE_STATUS.STAGED
    stagedCourse.teacher = payload.teachers
    // 同步班级状态（saveSelectedCourses 依赖 detail.status 判定待选/已选）。
    const matched = stagedCourse.courseDetail.find((detail) => detail.code === payload.code)
    if (matched) matched.status = COURSE_STATUS.STAGED
  }
}

/** 按班级课号从占用表移除（custom 伪课号精确匹配；真实课号走基础课号归一）。 */
function deleteOccupedByCode(occupied: PkOccupyCell[][][], code: string): PkOccupyCell[][][] {
  if (code.startsWith(CUSTOM_EVENT_CODE_PREFIX)) {
    return occupied.map((row) => row.map((cell) => cell.filter((item) => item.code !== code)))
  }
  return occupied.map((row) =>
    row.map((cell) => cell.filter((item) => getCourseBaseCode(item.code) !== getCourseBaseCode(code))),
  )
}

// ---- 对外 API ----

export interface StageCourseResult {
  added: boolean
  /** 容忍式冲突：入表前与已占课程的冲突列表（同课换班不计），供 UI 标注。 */
  conflicts?: PkConflictItem[]
}

export interface ScheduleStats {
  courseCount: number
  totalCredit: number
  creditsByNature: CreditsByNature
  totalHours: number
  conflictCount: number
}

/** 云端快照入参（wire 形状四字段；宽松 unknown 便于直接接住 JSON，
 *  applyRemoteSnapshot 内部按 loadSolidify 同一容忍式 sanitize 处理）。 */
export interface ScheduleRemoteSnapshotInput {
  plans: unknown
  activePlanId: unknown
  majorSelected: unknown
  weekView: unknown
}

export function useScheduleStore() {
  function setMajorInfo(payload: PkMajorSelection): void {
    state.majorSelected = { ...payload }
    state.flags.majorNotChanged = false
  }

  function setCompulsoryCourses(payload: PkCourse[]): void {
    state.commonLists.compulsoryCourses = sanitizeCourseCollection(payload)
    state.flags.majorNotChanged = true
  }

  function setOptionalTypes(payload: PkOptionalType[]): void {
    state.commonLists.optionalTypes = sanitizeOptionalTypes(payload)
  }

  function setOptionalCourses(payload: PkCourse[]): void {
    state.commonLists.optionalCourses = sanitizeCourseCollection(payload)
  }

  function setSearchedCourses(payload: PkCourse[]): void {
    state.commonLists.searchCourses = sanitizeCourseCollection(payload)
  }

  function pushStagedCourse(payload: PkStagedCourse): void {
    const sanitized = sanitizeStagedCourse(payload)
    if (!sanitized.courseCode) return
    const plan = activePlan()
    plan.stagedCourses = [...plan.stagedCourses, sanitized]
    state.commonLists.stagedCourses = plan.stagedCourses
  }

  function popStagedCourse(courseCode: string): void {
    removeCourseFromSchedule(courseCode)
    state.clickedCourseInfo = { courseCode: '', courseName: '', teacherCode: '', teacherName: '' }
  }

  /**
   * 清除备选课程已选中的教学班（反选）：所有 STAGED(1)/SELECTED(2) 的 courseDetail
   * 重置为 UNSELECTED(0)，已保存班级同步移出 selectedCourses，课程自身 status
   * 降回 UNSELECTED(0)，之后重建派生态。
   * 与 popStagedCourse 的区别：课程条目仍留在备选列表中，不会退课。
   * 调用方契约：STAGED 课程可直接清除；已保存（SELECTED）课程属于已保存数据，
   * 破坏性移除入口（RoughList）须先走确认弹窗，反选入口（DetailList 的双向
   * 「已加入」切换）为即时操作——两处语义均为有意设计。
   */
  function clearStagedCourseClass(courseCode: string): void {
    const plan = activePlan()
    const course = plan.stagedCourses.find((c) => c.courseCode === courseCode)
    if (!course) return
    for (const detail of course.courseDetail) {
      if (detail.status === COURSE_STATUS.STAGED || detail.status === COURSE_STATUS.SELECTED) {
        detail.status = COURSE_STATUS.UNSELECTED
      }
    }
    plan.selectedCourses = plan.selectedCourses.filter((code) => !classBelongsTo(code, course))
    state.commonLists.selectedCourses = plan.selectedCourses
    course.status = COURSE_STATUS.UNSELECTED
    course.teacher = []
    syncActiveView()
  }

  function setClickedCourseInfo(payload: PkClickedCourse): void {
    state.clickedCourseInfo = { ...payload }
  }

  /** 学期/年级/专业任一变更：清空所有方案（防跨学期污染）。 */
  function clearStagedAndSelectedCourses(): void {
    for (const plan of state.plans) {
      plan.stagedCourses = []
      plan.selectedCourses = []
      plan.customEvents = []
    }
    state.clickedCourseInfo = { courseCode: '', courseName: '', teacherCode: '', teacherName: '' }
    syncActiveView()
  }

  /**
   * 容忍式加课：总是入表并返回入表前的冲突列表（同课换班不计），
   * 由 UI 决定如何标注（课表 ⚠ / 列表红标 / flash 提示），不再阻断。
   */
  function stageCourse(payload: PkCourseDetail): StageCourseResult {
    const conflicts = findConflicts(payload, state.occupied).filter(
      (conflict) => !isSameCourse(conflict.code, payload.code),
    )
    appendToTimeTable(payload)
    return { added: true, conflicts }
  }

  /** 保存课表：激活方案内所有待选（status=1）班级升为已选（status=2）。 */
  function saveSelectedCourses(): void {
    const plan = activePlan()
    const selected = [...plan.selectedCourses]
    for (const course of plan.stagedCourses) {
      if (course.status !== COURSE_STATUS.STAGED) continue
      course.status = COURSE_STATUS.SELECTED
      for (const detail of course.courseDetail) {
        if (detail.status === COURSE_STATUS.STAGED) {
          detail.status = COURSE_STATUS.SELECTED
          if (!selected.includes(detail.code)) selected.push(detail.code)
        } else if (detail.status === COURSE_STATUS.SELECTED) {
          detail.status = COURSE_STATUS.UNSELECTED
          const index = selected.indexOf(detail.code)
          if (index >= 0) selected.splice(index, 1)
        }
      }
    }
    plan.selectedCourses = selected
    state.commonLists.selectedCourses = selected
  }

  // ---- 方案 CRUD ----

  /** 新增方案；达到 MAX_PLANS 上限时返回 null（UI 禁用按钮兜底）。 */
  function createPlan(): PkPlan | null {
    if (state.plans.length >= MAX_PLANS) return null
    const plan = createEmptyPlan(nextPlanName())
    state.plans = [...state.plans, plan]
    return plan
  }

  function switchPlan(planId: string): void {
    if (!state.plans.some((plan) => plan.id === planId)) return
    state.activePlanId = planId
    state.clickedCourseInfo = { courseCode: '', courseName: '', teacherCode: '', teacherName: '' }
    syncActiveView()
    solidify()
  }

  function deletePlan(planId: string): void {
    const remaining = state.plans.filter((plan) => plan.id !== planId)
    if (remaining.length === 0) {
      // 删最后一个：自动建空方案，保证始终至少一个；remaining 为空 → 名称回到「方案 1」。
      const fresh = createEmptyPlan(nextPlanName(remaining))
      state.plans = [fresh]
      state.activePlanId = fresh.id
    } else {
      state.plans = remaining
      if (state.activePlanId === planId) state.activePlanId = remaining[0].id
    }
    state.clickedCourseInfo = { courseCode: '', courseName: '', teacherCode: '', teacherName: '' }
    syncActiveView()
    solidify()
  }

  /** 清空当前方案（保留方案壳）。 */
  function clearActivePlan(): void {
    const plan = activePlan()
    plan.stagedCourses = []
    plan.selectedCourses = []
    plan.customEvents = []
    state.clickedCourseInfo = { courseCode: '', courseName: '', teacherCode: '', teacherName: '' }
    syncActiveView()
    solidify()
  }

  /**
   * 重命名方案：trim 后为空拒绝、与现名相同不动作（对齐移动端 renamePlan 语义）。
   * 返回是否实际发生变更（false = 无效名 / 同名 / 方案不存在）。
   */
  function renamePlan(planId: string, name: string): boolean {
    const plan = state.plans.find((item) => item.id === planId)
    if (!plan) return false
    const trimmed = name.trim()
    if (!trimmed || trimmed === plan.name) return false
    plan.name = trimmed
    solidify()
    return true
  }

  /**
   * 复制方案：达到 MAX_PLANS 上限或方案不存在返回 null（UI 禁用入口兜底）。
   * JSON 深拷贝避免副本与原方案共享数组引用；
   * 换新 id、续号命名（nextPlanName 取现存最大序号 +1，避免与现有方案重名），追加到列表。
   * 激活副本由调用方（UI）走 switchPlan，与 createPlan 保持一致。
   */
  function duplicatePlan(planId: string): PkPlan | null {
    if (state.plans.length >= MAX_PLANS) return null
    const source = state.plans.find((item) => item.id === planId)
    if (!source) return null
    const clone = JSON.parse(JSON.stringify(source)) as PkPlan
    clone.id = genId('plan')
    clone.name = nextPlanName()
    clone.createdAt = Date.now()
    state.plans = [...state.plans, clone]
    return clone
  }

  // ---- 自定义占位事件 ----

  // 多个星期分别保存为单日占位，只重算一次课表并持久化一次。
  function addCustomEvents(inputs: Omit<PkCustomEvent, 'id'>[]): PkCustomEvent[] {
    const events = inputs.map(sanitizeCustomEvent)
    if (!events.length || events.some(event => !event.day || !event.sections.length || !event.weeks.length)) return []
    const plan = activePlan()
    plan.customEvents = [...plan.customEvents, ...events]
    syncActiveView()
    solidify()
    return events
  }

  function addCustomEvent(input: Omit<PkCustomEvent, 'id'>): PkCustomEvent | null {
    return addCustomEvents([input])[0] ?? null
  }

  function updateCustomEvent(id: string, patch: Partial<Omit<PkCustomEvent, 'id'>>): boolean {
    const plan = activePlan()
    const index = plan.customEvents.findIndex((event) => event.id === id)
    if (index < 0) return false
    const merged = sanitizeCustomEvent({ ...plan.customEvents[index], ...patch })
    if (merged.day < 1 || merged.sections.length === 0 || merged.weeks.length === 0) return false
    plan.customEvents = plan.customEvents.map((event, i) => (i === index ? merged : event))
    syncActiveView()
    solidify()
    return true
  }

  function removeCustomEvent(id: string): void {
    const plan = activePlan()
    plan.customEvents = plan.customEvents.filter((event) => event.id !== id)
    syncActiveView()
    solidify()
  }
  // ---- 周次视图 ----

  function setWeekView(view: PkWeekView): void {
    state.weekView = sanitizeWeekView(view) ?? { week: null, useCurrent: false }
    solidify()
  }

  /** 学期字典写入（MajorSelector 加载 P1 后回填，供周次定位/日期条消费）。 */
  function setCalendars(payload: PkCalendar[]): void {
    state.calendars = Array.isArray(payload) ? payload : []
  }

  /** 节次作息覆盖写入（页面 props 注入；后台未配置时为空数组走默认表）。 */
  function setSectionTimeOverrides(payload: SectionTime[]): void {
    state.sectionTimeOverrides = Array.isArray(payload) ? payload : []
  }

  // ---- 同步 ----

  function setUpdateTime(payload: string): void {
    state.updateTime = payload
    writeStorage(STORAGE_KEYS.updateTime, payload)
  }

  function setLatestUpdateTime(payload: string): void {
    state.latestUpdateTime = payload
  }

  function setDataOutdated(payload: boolean): void {
    state.flags.isDataOutdated = payload
  }

  /** 同步最新数据（元数据同步）：仅推进同步时间并清除过期标记。
   * 方案课程与自定义占位是用户数据，不由同步清空；也不再移除持久化键
   * （空课号同步时清掉 pk.plans 会让刷新后多方案塌缩、占位丢失）。 */
  function syncLatestData(): void {
    state.updateTime = state.latestUpdateTime
    writeStorage(STORAGE_KEYS.updateTime, state.updateTime)
    state.flags.isDataOutdated = false
  }


  /**
   * P12 同步结果应用到全部方案（跨方案并集请求后调用）：
   * 各方案按课号命中替换课程详情，保留该方案的班级排课状态；updateTime 全局推进。
   */
  function applySyncToAllPlans(detailsByCode: Record<string, PkCourseDetail[]>): void {
    for (const plan of state.plans) {
      plan.stagedCourses = plan.stagedCourses
        .map((course) => {
          const details = detailsByCode[course.courseCode]
          if (!details || details.length === 0) return course
          return {
            ...course,
            courseDetail: details.map((detail) => ({
              ...detail,
              status: course.courseDetail.find((old) => old.code === detail.code)?.status ?? 0,
            })),
          }
        })
        .filter((course) => course.courseCode)
    }
    syncActiveView()

    state.updateTime = state.latestUpdateTime
    state.flags.isDataOutdated = false
    solidify()
  }

  // ---- 云同步（#537：快照出口 / 云端整包采用 / 同步时钟）----

  /** 云同步快照：四字段 JSON 深拷贝（即上传 wire 形状，与后续内存变更隔离）。 */
  function snapshotForSync(): {
    plans: PkPlan[]
    activePlanId: string
    majorSelected: PkMajorSelection
    weekView: PkWeekView
  } {
    return JSON.parse(
      JSON.stringify({
        plans: state.plans,
        activePlanId: state.activePlanId,
        majorSelected: state.majorSelected,
        weekView: state.weekView,
      }),
    )
  }

  /** 整包采用云端快照：applyingRemote 守卫下原子替换四字段并重建派生态
   *  （不走 setMajorInfo / clearStagedAndSelectedCourses 的「换专业清空」路径；
   *  尾部 solidify 被守卫抑制，不触发云同步钩子）。pk.syncedAt 由调用方推进。 */
  function applyRemoteSnapshot(snap: ScheduleRemoteSnapshotInput): void {
    // 云端只保存本科方案：研究生模式下忽略，防止覆盖研究生本机方案。
    if (state.audience !== 'undergraduate') return
    applyingRemote = true
    try {
      const plans = ensureArray<unknown>(snap.plans).map(sanitizePlan)
      state.plans = plans.length > 0 ? plans : [createEmptyPlan()]
      const activeId = typeof snap.activePlanId === 'string' ? snap.activePlanId : ''
      state.activePlanId = state.plans.some((plan) => plan.id === activeId) ? activeId : state.plans[0].id
      state.majorSelected = sanitizeMajorSelected(snap.majorSelected)
      state.weekView = sanitizeWeekView(snap.weekView) ?? { week: null, useCurrent: false }
      state.clickedCourseInfo = { courseCode: '', courseName: '', teacherCode: '', teacherName: '' }
      state.flags.majorNotChanged = false
      state.remoteRevision = (state.remoteRevision ?? 0) + 1
      syncActiveView()
      solidify()
    } finally {
      applyingRemote = false
    }
  }

  /** Replace only plan content; week, active selection and major stay device-local.
   *  Preserves clickedCourseInfo when the same active plan still contains that course so
   *  background cloud sync does not blank out an open class-picker modal, and avoids
   *  bumping remoteRevision (which remounts ScheduleMajorSelector). */
  function applyPlanItems(plans: PkPlan[]): void {
    if (state.audience !== 'undergraduate') return
    applyingRemote = true
    try {
      const sanitized = ensureArray<unknown>(plans).map(sanitizePlan)
      state.plans = sanitized.length > 0 ? sanitized : [createEmptyPlan()]
      const prevActiveId = state.activePlanId
      state.activePlanId = state.plans.some((plan) => plan.id === prevActiveId)
        ? prevActiveId
        : state.plans[0].id
      const clickedCode = state.clickedCourseInfo.courseCode
      if (clickedCode) {
        const stillInActivePlan =
          state.activePlanId === prevActiveId &&
          activePlan().stagedCourses.some((course) => course.courseCode === clickedCode)
        if (!stillInActivePlan) {
          state.clickedCourseInfo = { courseCode: '', courseName: '', teacherCode: '', teacherName: '' }
        }
      }
      syncActiveView()
      solidify()
    } finally {
      applyingRemote = false
    }
  }

  /** 记录服务端权威同步时钟（PUT 成功 / 整包采用云端后调用）。 */
  function markSynced(updatedAt: string): boolean {
    if (state.audience !== 'undergraduate') return false
    const snapshot = snapshotForSync()
    for (const key of ['plans', 'activePlanId', 'majorSelected', 'weekView'] as const) {
      if (!writeStorage(STORAGE_KEYS[key], snapshot[key])) return false
    }
    if (!writeStorage(STORAGE_KEYS.syncedAt, updatedAt)) return false
    return writeStorage('pk.syncDirty', false)
  }

  function markSyncDirty(): void { writeStorage('pk.syncDirty', true) }
  function isSyncDirty(): boolean { return safeParseJson(readStorage('pk.syncDirty')) === true }
  function getSyncOwner(): number { return safeParseJson<number>(readStorage('pk.syncOwner')) ?? 0 }
  function setSyncOwner(id: number): boolean { return writeStorage('pk.syncOwner', id) }

  /** 读取同步时钟（无记录返回空串；与云端 updatedAt 不一致时进页弹冲突弹窗）。 */
  function getSyncedAt(): string {
    return safeParseJson<string>(readStorage(STORAGE_KEYS.syncedAt)) ?? ''
  }

  /** 持久化关键状态到 localStorage（v2：plans/activePlanId/weekView；派生态不再写入）。 */
  function solidify(): void {
    writeStorage(scopedKey('majorSelected'), state.majorSelected)
    writeStorage(scopedKey('plans'), state.plans)
    writeStorage(scopedKey('activePlanId'), state.activePlanId)
    writeStorage(scopedKey('weekView'), state.weekView)
    // 研究生方案只存本机，不标脏、不上传。
    if (state.audience !== 'undergraduate') return
    // 云同步钩子：本地真实变更才标脏/上传；整包采用云端（applyingRemote）不回灌。
    const payload = JSON.stringify(state.plans)
    const changed = lastSyncPayload !== payload
    lastSyncPayload = payload
    if (!applyingRemote && changed) solidifyHook?.()
  }

  /** 从 localStorage 恢复（v1 旧键迁移 → v2；损坏即回退空方案）。 */
  function loadSolidify(): void {
    const majorSelected = safeParseJson(readStorage(scopedKey('majorSelected')))
    if (majorSelected) state.majorSelected = sanitizeMajorSelected(majorSelected)

    const plansRaw = safeParseJson(readStorage(scopedKey('plans')))
    if (Array.isArray(plansRaw)) {
      const plans = ensureArray<unknown>(plansRaw).map(sanitizePlan)
      state.plans = plans.length > 0 ? plans : [createEmptyPlan()]
    } else if (state.audience !== 'undergraduate') {
      state.plans = [createEmptyPlan()]
    } else {
      // v1 → v2 迁移：旧单方案数据包装为「方案一」；旧键只读保留（回滚兼容）。
      const legacyStaged = safeParseJson(readStorage(STORAGE_KEYS.legacyStagedCourses))
      const legacySelected = safeParseJson(readStorage(STORAGE_KEYS.legacySelectedCourses))
      const plan = createEmptyPlan(i18n.global.t('schedule.planDefaultName', { n: 1 }))
      if (Array.isArray(legacyStaged)) {
        plan.stagedCourses = ensureArray<unknown>(legacyStaged).map(sanitizeStagedCourse).filter((course) => course.courseCode)
      }
      if (Array.isArray(legacySelected)) {
        plan.selectedCourses = ensureArray<unknown>(legacySelected).filter((item): item is string => typeof item === 'string')
      }
      state.plans = [plan]
    }

    const activeId = safeParseJson<string>(readStorage(scopedKey('activePlanId')))
    state.activePlanId =
      typeof activeId === 'string' && state.plans.some((plan) => plan.id === activeId)
        ? activeId
        : state.plans[0].id

    const weekView = safeParseJson(readStorage(scopedKey('weekView')))
    state.weekView = sanitizeWeekView(weekView) ?? { week: null, useCurrent: false }

    const collapsed = readStorage(STORAGE_KEYS.configCollapsed)
    if (collapsed === '1') {
      state.isConfigCollapsed = true
    } else if (collapsed === '0') {
      state.isConfigCollapsed = false
    }

    syncActiveView()
    lastSyncPayload = JSON.stringify(state.plans)
  }

  function setConfigCollapsed(collapsed: boolean): void {
    state.isConfigCollapsed = collapsed
    try {
      if (typeof window !== 'undefined') {
        window.localStorage?.setItem(STORAGE_KEYS.configCollapsed, collapsed ? '1' : '0')
      }
    } catch {
      // ignore
    }
  }

  /** 仅恢复同步时间（不触发课程缓存校验）。 */
  function loadSolidifyTime(): void {
    const updateTime = readStorage(STORAGE_KEYS.updateTime)
    if (updateTime) state.updateTime = updateTime
  }

  /**
   * 切换受众（本科 ↔ 研究生）：持久化选择，换到对应命名空间重新加载方案。
   * 两个受众的方案互不覆盖；会话内课程列表与学期字典清空后由选择器按新受众重载。
   * 调用方负责先停止云同步，切回本科后再启动（研究生方案不上传）。
   */
  function setAudience(next: PkAudience): void {
    if (next === state.audience) return
    state.audience = next
    writeStorage(AUDIENCE_STORAGE_KEY, next)
    state.majorSelected = { calendarId: undefined, grade: undefined, major: undefined }
    const plan = createEmptyPlan()
    state.plans = [plan]
    state.activePlanId = plan.id
    state.commonLists = createEmptyCommonLists()
    state.calendars = []
    state.clickedCourseInfo = { courseCode: '', courseName: '', teacherCode: '', teacherName: '' }
    state.flags.majorNotChanged = false
    // 重新挂载学期选择器，按新受众加载学期字典。
    state.remoteRevision = (state.remoteRevision ?? 0) + 1
    loadSolidify()
  }

  function isGraduate(): boolean {
    return state.audience === 'graduate'
  }

  /** 排课上下文是否就绪：本科需学期+年级+专业；研究生只需学期（研究生数据没有培养方案）。 */
  function isMajorSelected(): boolean {
    if (state.audience === 'graduate') return Boolean(state.majorSelected.calendarId)
    return Boolean(
      state.majorSelected.calendarId &&
        state.majorSelected.grade !== undefined &&
        state.majorSelected.major,
    )
  }

  /** 统计（当前方案）：门数 / 总学分 / 总学时（Σ 节数×周数）/ 冲突门数。 */
  function stats(): ScheduleStats {
    const plan = activePlan()
    const conflicts = deriveConflicts(state.occupied)
    const enrolled: PkStagedCourse[] = []
    let totalHours = 0
    for (const course of plan.stagedCourses) {
      const arranged = course.courseDetail.filter(
        (detail) => detail.status === COURSE_STATUS.STAGED || detail.status === COURSE_STATUS.SELECTED,
      )
      if (arranged.length === 0) continue
      enrolled.push(course)
      for (const detail of arranged) {
        for (const arrangement of detail.arrangementInfo) {
          totalHours += arrangement.occupyTime.length * arrangement.occupyWeek.length
        }
      }
    }
    const conflictCount = [...conflicts.keys()].filter(
      (key) => !key.startsWith(CUSTOM_EVENT_CODE_PREFIX),
    ).length
    const { total, byNature } = creditStatsByNature(enrolled)
    return {
      courseCount: enrolled.length, totalCredit: total, creditsByNature: byNature,
      totalHours, conflictCount,
    }
  }

  return {
    // 直接暴露 reactive state（对齐 shell-state.ts 惯例）；组件按约定只读消费，
    // 数据修改一律走下方操作方法。运行时 Vue proxy 仍会拦截误写。
    state,
    readTimeTableRows,
    setMajorInfo,
    setCompulsoryCourses,
    setOptionalTypes,
    setOptionalCourses,
    setSearchedCourses,
    pushStagedCourse,
    popStagedCourse,
    clearStagedCourseClass,
    setClickedCourseInfo,
    clearStagedAndSelectedCourses,
    stageCourse,
    saveSelectedCourses,
    createPlan,
    switchPlan,
    deletePlan,
    clearActivePlan,
    renamePlan,
    duplicatePlan,
    addCustomEvent,
    addCustomEvents,
    updateCustomEvent,
    removeCustomEvent,
    setWeekView,
    setCalendars,
    setSectionTimeOverrides,
    setUpdateTime,
    setLatestUpdateTime,
    setDataOutdated,
    syncLatestData,
    applySyncToAllPlans,
    snapshotForSync,
    applyRemoteSnapshot,
    applyPlanItems,
    markSynced,
    getSyncedAt,
    markSyncDirty,
    isSyncDirty,
    getSyncOwner,
    setSyncOwner,
    solidify,
    loadSolidify,
    loadSolidifyTime,
    setAudience,
    isGraduate,
    isMajorSelected,
    stats,
    setConfigCollapsed,
  }
}
