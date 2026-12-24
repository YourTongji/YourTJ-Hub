// 排课器 ⇄ 外部 agent 交接（.agents/skills/yourtj-course-selection）。
// 去程：把学期/专业/当前方案拼成一段提示词，连同站内 skill 地址交给 agent。
// 回程：agent 按 SKILL.md 生成 {v:1,calendarId,name,items} 的 base64url，放进
// /schedule#import=… 的 fragment（不发往服务器）；用户确认后导入为新方案，
// 已登录本科生由现有云同步上传。格式改动须同步 SKILL.md 与 reference.md。
import type { PkCourse, PkCourseDetail, PkStagedCourse } from '@/site/types/pk'
import type { PkCourseSearchInput } from '@/runtime/pk-api'
import type { useScheduleStore } from '@/site/composables/useScheduleStore'

export const HANDOFF_SKILL = 'yourtj-course-selection'
export const HANDOFF_HASH_PREFIX = '#import='
export const HANDOFF_MAX_ITEMS = 40
export const HANDOFF_NAME_MAX = 40

const COURSE_CODE = /^[A-Z0-9]{2,20}$/
const CLASS_CODE = /^[A-Z0-9._-]{2,32}$/

export interface HandoffItem {
  course: string
  class?: string
}

export interface HandoffPayload {
  v: 1
  calendarId: number
  name?: string
  items: HandoffItem[]
}

export type HandoffParseError = 'malformed' | 'version' | 'items'

export type HandoffParseResult =
  | { ok: true; payload: HandoffPayload }
  | { ok: false; error: HandoffParseError }

export function skillFileUrl(origin: string, file = 'SKILL.md'): string {
  return `${origin.replace(/\/+$/, '')}/skills/${HANDOFF_SKILL}/${file}`
}

function toBase64Url(text: string): string {
  let binary = ''
  for (const byte of new TextEncoder().encode(text)) binary += String.fromCharCode(byte)
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')
}

function fromBase64Url(token: string): string {
  const base64 = token.replace(/-/g, '+').replace(/_/g, '/')
  const binary = atob(base64 + '='.repeat((4 - (base64.length % 4)) % 4))
  return new TextDecoder('utf-8', { fatal: true }).decode(Uint8Array.from(binary, (char) => char.charCodeAt(0)))
}

export function encodeHandoff(payload: HandoffPayload): string {
  return toBase64Url(JSON.stringify(payload))
}

/** 从 location.hash 取出导入令牌；不是导入链接时返回 null。 */
export function handoffTokenFromHash(hash: string): string | null {
  if (!hash.startsWith(HANDOFF_HASH_PREFIX)) return null
  return hash.slice(HANDOFF_HASH_PREFIX.length) || null
}

function validate(raw: unknown): HandoffParseResult {
  if (!raw || typeof raw !== 'object') return { ok: false, error: 'malformed' }
  const value = raw as Record<string, unknown>
  if (value.v !== 1) return { ok: false, error: 'version' }
  if (!Number.isInteger(value.calendarId) || (value.calendarId as number) <= 0) return { ok: false, error: 'malformed' }
  if (!Array.isArray(value.items) || value.items.length === 0 || value.items.length > HANDOFF_MAX_ITEMS) {
    return { ok: false, error: 'items' }
  }
  const items: HandoffItem[] = []
  const seen = new Set<string>()
  for (const entry of value.items) {
    if (!entry || typeof entry !== 'object') return { ok: false, error: 'items' }
    const { course, class: classCode } = entry as Record<string, unknown>
    const code = typeof course === 'string' ? course.trim().toUpperCase() : ''
    if (!COURSE_CODE.test(code)) return { ok: false, error: 'items' }
    if (seen.has(code)) continue
    seen.add(code)
    const item: HandoffItem = { course: code }
    if (classCode !== undefined && classCode !== null && classCode !== '') {
      const normalized = typeof classCode === 'string' ? classCode.trim().toUpperCase() : ''
      if (!CLASS_CODE.test(normalized)) return { ok: false, error: 'items' }
      item.class = normalized
    }
    items.push(item)
  }
  const name = typeof value.name === 'string' ? value.name.trim().slice(0, HANDOFF_NAME_MAX) : ''
  return {
    ok: true,
    payload: { v: 1, calendarId: value.calendarId as number, ...(name ? { name } : {}), items },
  }
}

/** 接受完整链接、裸 base64url 令牌或 JSON 原文（链接过长时 agent 会另附 JSON）。 */
export function parseHandoff(input: string): HandoffParseResult {
  let text = input.trim()
  const marker = text.indexOf(HANDOFF_HASH_PREFIX)
  if (marker >= 0) text = text.slice(marker + HANDOFF_HASH_PREFIX.length).split(/\s/)[0] ?? ''
  try {
    return validate(JSON.parse(text.startsWith('{') ? text : fromBase64Url(text)))
  } catch {
    return { ok: false, error: 'malformed' }
  }
}

export interface HandoffPromptContext {
  skillUrl: string
  term?: { id: number; name?: string }
  grade?: number
  major?: { code: string; name?: string }
  /** 当前方案的课程：课号与已排班级。 */
  current: Array<{ course: string; class?: string }>
  wishes: string
}

type Translate = (key: string, values?: Record<string, unknown>) => string

/** 去程提示词：只放 agent 做决定需要的上下文，接口细节留给 skill 本身。 */
export function buildHandoffPrompt(t: Translate, context: HandoffPromptContext): string {
  const lines = [t('schedule.handoff.promptIntro', { url: context.skillUrl })]
  if (context.term) {
    lines.push(t('schedule.handoff.promptTerm', { name: context.term.name || context.term.id, id: context.term.id }))
  }
  if (context.grade && context.major) {
    lines.push(t('schedule.handoff.promptMajor', {
      grade: context.grade,
      name: context.major.name || context.major.code,
      code: context.major.code,
    }))
  }
  if (context.current.length) {
    const list = context.current.map((item) => (item.class ? `${item.course}/${item.class}` : item.course)).join(', ')
    lines.push(t('schedule.handoff.promptCurrent', { list }))
  }
  const wishes = context.wishes.trim()
  if (wishes) lines.push(t('schedule.handoff.promptWishes', { wishes }))
  lines.push(t('schedule.handoff.promptOutro'))
  return lines.join('\n')
}

type ScheduleStore = ReturnType<typeof useScheduleStore>

export type HandoffBlocker = 'graduate' | 'noCalendar' | 'calendarMismatch' | 'planLimit'

export function handoffBlocker(store: ScheduleStore, payload: HandoffPayload, maxPlans: number): HandoffBlocker | null {
  if (store.isGraduate()) return 'graduate'
  const calendarId = store.state.majorSelected.calendarId
  if (calendarId === undefined) return 'noCalendar'
  if (calendarId !== payload.calendarId) return 'calendarMismatch'
  if (store.state.plans.length >= maxPlans) return 'planLimit'
  return null
}

export interface HandoffApi {
  searchPkCourses: (input: PkCourseSearchInput) => Promise<PkCourse[]>
  getPkCourseDetails: (calendarId: number, courseCodes: string[]) => Promise<Record<string, PkCourseDetail[]>>
}

export interface HandoffImportResult {
  planName: string
  added: number
  /** 按 class 成功排入课表的课程数。 */
  placed: number
  /** 本学期找不到的课号。 */
  missingCourses: string[]
  /** 课程找到了但班级不存在（课程已加入备选，未排入课表）。 */
  missingClasses: string[]
}

export class HandoffImportError extends Error {
  constructor(readonly reason: HandoffBlocker | 'nothingFound') {
    super(reason)
  }
}

async function forEachLimited<T>(items: T[], limit: number, run: (item: T) => Promise<void>): Promise<void> {
  const queue = [...items]
  await Promise.all(Array.from({ length: Math.min(limit, queue.length) }, async () => {
    for (let item = queue.shift(); item !== undefined; item = queue.shift()) await run(item)
  }))
}

function stagedFrom(course: PkCourse, courseType: string, details: PkCourseDetail[]): PkStagedCourse {
  return {
    courseCode: course.courseCode,
    courseName: `${course.courseName}(${course.courseCode})`,
    courseNameReserved: course.courseName,
    credit: course.credit,
    courseType,
    courseNature: course.courseNature,
    teacher: [],
    status: 0,
    courseDetail: details.map((detail) => ({ ...detail, status: 0 })),
  }
}

/**
 * 导入为新方案：先把所有网络请求做完，再建方案，失败时不留空方案。
 * 课程信息优先取已加载的计划内/选修/检索列表，否则按课号精确检索。
 */
export async function importHandoff(
  store: ScheduleStore,
  payload: HandoffPayload,
  api: HandoffApi,
  maxPlans: number,
): Promise<HandoffImportResult> {
  const blocker = handoffBlocker(store, payload, maxPlans)
  if (blocker) throw new HandoffImportError(blocker)

  const { calendarId } = payload
  const lists = store.state.commonLists
  const known = new Map<string, { course: PkCourse; type: string }>()
  for (const course of lists.compulsoryCourses) {
    if (!known.has(course.courseCode)) known.set(course.courseCode, { course, type: '必' })
  }
  for (const course of [...lists.optionalCourses, ...lists.searchCourses]) {
    if (!known.has(course.courseCode)) known.set(course.courseCode, { course, type: '选' })
  }
  const codes = payload.items.map((item) => item.course)
  await forEachLimited(codes.filter((code) => !known.has(code)), 4, async (code) => {
    const found = await api.searchPkCourses({ calendarId, courseCode: code }).catch(() => [])
    const exact = found.find((course) => course.courseCode.toUpperCase() === code)
    if (exact) known.set(code, { course: exact, type: '选' })
  })
  const resolved = codes.filter((code) => known.has(code))
  const detailMap = resolved.length ? await api.getPkCourseDetails(calendarId, resolved) : {}

  const entries = payload.items.flatMap((item) => {
    const hit = known.get(item.course)
    if (!hit) return []
    const own = hit.type === '必' ? hit.course.courseDetail : []
    const details = own.length ? own : detailMap[item.course] ?? []
    return details.length ? [{ item, hit, details }] : []
  })
  if (!entries.length) throw new HandoffImportError('nothingFound')

  const plan = store.createPlan()
  if (!plan) throw new HandoffImportError('planLimit')
  store.switchPlan(plan.id)
  if (payload.name) store.renamePlan(plan.id, payload.name)

  let placed = 0
  const missingClasses: string[] = []
  for (const { item, hit, details } of entries) {
    store.pushStagedCourse(stagedFrom(hit.course, hit.type, details))
    if (!item.class) continue
    const staged = store.state.commonLists.stagedCourses.find((course) => course.courseCode === hit.course.courseCode)
    const detail = staged?.courseDetail.find((candidate) => candidate.code.toUpperCase() === item.class)
    if (!detail) {
      missingClasses.push(item.class)
      continue
    }
    store.setClickedCourseInfo({ courseCode: hit.course.courseCode, courseName: hit.course.courseName })
    store.stageCourse(detail)
    placed += 1
  }
  store.setClickedCourseInfo({ courseCode: '', courseName: '' })
  store.solidify()

  const imported = new Set(entries.map((entry) => entry.item.course))
  return {
    planName: store.state.plans.find((candidate) => candidate.id === plan.id)?.name ?? plan.name,
    added: entries.length,
    placed,
    missingCourses: codes.filter((code) => !imported.has(code)),
    missingClasses,
  }
}
