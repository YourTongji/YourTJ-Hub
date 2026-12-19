// 排课器时间工具：周次掩码、交集判断、arrangeInfoText 文本解析。
//
// 冲突检测以「同一天 + 同一节次 + 周次交集非空」为判据，因此核心是
// 把周次数组转成位掩码做 O(1) 交集；文本解析器作为后端只返回
// arrangeInfoText（原始文本）时的降级手段。

import type { PkCalendar } from '../types/pk'

/** 周次位掩码：bit i 置位 = 第 i+1 周上课。周次范围 [1,16]。 */
export type WeekMask = number

/** 学年周数上限（一系统 16 周/学期）。 */
export const MAX_WEEK = 16

/** 从展开的周次数组构建位掩码。非法周次（非整数 / 越界）忽略。 */
export function buildWeekMask(weeks: readonly number[]): WeekMask {
  let mask = 0
  for (const week of weeks) {
    if (Number.isInteger(week) && week >= 1 && week <= MAX_WEEK) {
      mask |= 1 << (week - 1)
    }
  }
  return mask
}

/** 两个周次数组是否有交集。 */
export function weeksOverlap(a: readonly number[], b: readonly number[]): boolean {
  return a.some((week) => b.includes(week))
}

/** 两个周次掩码是否有交集。 */
export function weekMasksOverlap(a: WeekMask, b: WeekMask): boolean {
  return (a & b) !== 0
}

/** 排课文本解析结果（一段上课安排）。 */
export interface PkArrangementParse {
  weekStart: number
  weekEnd: number
  /** 单周 / 双周 / 全周 */
  weekParity: 'odd' | 'even' | null
  /** 非连续周显式列出（如 "1,3,5周"）；区间型为空数组 */
  specificWeeks: number[]
  /** 星期 1-7 */
  day: number
  /** 节次起点 1-12 */
  sectionStart: number
  /** 节次终点 1-12 */
  sectionEnd: number
  /** 地点原文（无则空串） */
  location: string
}

const DAY_MAP: Record<string, number> = {
  一: 1, 二: 2, 三: 3, 四: 4, 五: 5, 六: 6, 日: 7, 天: 7,
}

function parseDay(text: string): number | null {
  // 兼容「周一」与「星期一」
  const match = /(?:星期|周)([一二三四五六日天])/.exec(text)
  return match ? DAY_MAP[match[1]] ?? null : null
}

function parseWeeks(text: string): Pick<PkArrangementParse, 'weekStart' | 'weekEnd' | 'weekParity' | 'specificWeeks'> | null {
  // 奇偶后缀：1-8周(单周) / 1-8周(单) / 单周 / 双周
  let parity: 'odd' | 'even' | null = null
  if (/(单周|\(单\)|（单）)/.test(text)) parity = 'odd'
  else if (/(双周|\(双\)|（双）)/.test(text)) parity = 'even'

  // 周次片段：兼容 [1-8周]、1-8周、1、3、5周、1-3,5周（「周」必需，避免误吞节次区间）
  const weekToken = /\[?((?:\d{1,2}\s*[-~－—]\s*\d{1,2}|\d{1,2})(?:[、,，]\s*\d{1,2})*)\s*周\]?/.exec(text)
  if (!weekToken) return null

  const content = weekToken[1]
  const weeks = new Set<number>()
  // 区间型（1-8）展开
  const rangeMatch = /(\d{1,2})\s*[-~－—]\s*(\d{1,2})/.exec(content)
  if (rangeMatch) {
    const start = clampWeek(Number(rangeMatch[1]))
    const end = clampWeek(Number(rangeMatch[2]))
    for (let w = start; w <= end; w++) weeks.add(w)
  }
  // 枚举数字（含区间端点与 1-3,5 的尾部枚举）
  for (const m of content.matchAll(/\d{1,2}/g)) {
    weeks.add(clampWeek(Number(m[0])))
  }
  if (weeks.size === 0) return null

  let weekList = [...weeks].sort((a, b) => a - b)
  if (parity === 'odd') weekList = weekList.filter((w) => w % 2 === 1)
  if (parity === 'even') weekList = weekList.filter((w) => w % 2 === 0)
  if (weekList.length === 0) return null

  const isContiguous = weekList[weekList.length - 1] - weekList[0] + 1 === weekList.length
  return {
    weekStart: Math.min(...weekList),
    weekEnd: Math.max(...weekList),
    weekParity: parity,
    specificWeeks: isContiguous ? [] : weekList,
  }
}

function parseSections(text: string): { sectionStart: number; sectionEnd: number } | null {
  // 区间：3-4节 / 第3-4节 / 3～4节（「节」必需，避免误吞周次区间）
  const range = /(?:第)?(\d{1,2})\s*[-~－—]\s*(\d{1,2})\s*节/.exec(text)
  if (range) {
    const start = clampSection(Number(range[1]))
    const end = clampSection(Number(range[2]))
    return { sectionStart: Math.min(start, end), sectionEnd: Math.max(start, end) }
  }
  // 单节：第3节 / 3节
  const single = /(?:第)?(\d{1,2})\s*节/.exec(text)
  if (single) {
    const section = clampSection(Number(single[1]))
    return { sectionStart: section, sectionEnd: section }
  }
  return null
}

function clampWeek(value: number): number {
  if (!Number.isFinite(value)) return 1
  return Math.min(MAX_WEEK, Math.max(1, value))
}

function clampSection(value: number): number {
  if (!Number.isFinite(value)) return 1
  return Math.min(12, Math.max(1, value))
}

/**
 * 解析一段（或多段）arrangeInfoText 为结构化安排。
 *
 * 典型输入：`"1-8周 周一 3-4节 同济楼A201；9-16周 周三 5-6节 线上"`
 * 分段符：`；` `;` `|` 换行。解析失败的段被忽略（不抛错）。
 */
export function parseArrangeInfoText(text: string): PkArrangementParse[] {
  const result: PkArrangementParse[] = []
  const raw = String(text ?? '').trim()
  if (!raw) return result

  const segments = raw.split(/[；;|\n]/).map((s) => s.trim()).filter(Boolean)
  for (const segment of segments) {
    const day = parseDay(segment)
    if (day === null) continue // 无星期信息无法上表

    const sections = parseSections(segment)
    if (!sections) continue

    const weeks = parseWeeks(segment)
    if (!weeks) continue

    const location = segment
      .replace(/(?:星期|周)([一二三四五六日天])/g, '')
      .replace(/[（(](单|双)周?[)）]/g, '')
      .replace(/(?:第)?\d{1,2}\s*[-~－—]\s*\d{1,2}\s*周/g, '')
      .replace(/(?:第)?\d{1,2}(?:[、,，]\d{1,2})+\s*周/g, '')
      .replace(/(?:第)?\d{1,2}\s*周/g, '')
      .replace(/(?:第)?\d{1,2}\s*[-~－—]\s*\d{1,2}\s*节?/g, '')
      .replace(/(?:第)?\d{1,2}\s*节/g, '')
      .replace(/[\[\]]/g, '')
      .trim()

    result.push({ ...weeks, day, ...sections, location })
  }
  return result
}

/**
 * 课表行数：新 11 节制（calendarId >= 120 为 2025-2026 学年第 1 学期及以后）vs 旧 12 节制。
 * 数据不足（非数字）时按 12 节处理。
 */
export function maxRowsForCalendar(calendarId: number | undefined): number {
  if (typeof calendarId === 'number' && calendarId >= 120) return 11
  return 12
}

/** 同列课程的节次区间簇（相交/包含的课程归入同一格渲染）。 */
export interface PkDayCluster<T> {
  /** 簇内最早节次（1-based，格子锚定行）。 */
  start: number
  /** 簇内最晚节次（rowspan 覆盖到该行）。 */
  end: number
  items: T[]
}

/**
 * 把同一天的课程按节次区间聚类：区间相交（含包含、部分重叠）的课归为同格。
 * 容忍式冲突下部分重叠的课（如 1-2 节与 2-3 节）必须同格可见，
 * 不能让一块的 rowspan 吞掉另一块；不相交的课各自独立成格。
 */
export function clusterBySections<T extends { occupyTime: number[] }>(courses: T[]): PkDayCluster<T>[] {
  const sorted = [...courses].sort((a, b) => a.occupyTime[0] - b.occupyTime[0])
  const clusters: PkDayCluster<T>[] = []
  for (const course of sorted) {
    const start = course.occupyTime[0]
    const end = course.occupyTime[course.occupyTime.length - 1]
    const last = clusters[clusters.length - 1]
    if (last && start <= last.end) {
      last.end = Math.max(last.end, end)
      last.items.push(course)
    } else {
      clusters.push({ start, end, items: [course] })
    }
  }
  return clusters
}

/** 按校历起始日连续计周。仅计算日历日期，使用 UTC 避免时区和夏令时偏移。 */
export function formatWeekDateRange(
  calendar: Pick<PkCalendar, 'startDate' | 'endDate'> | null,
  week: number | null,
): string {
  if (!calendar) return ''
  const { startDate, endDate } = calendar
  if (week === null) return [startDate, endDate].filter(Boolean).join(' ~ ')
  if (!startDate || !Number.isInteger(week) || week < 1 || week > MAX_WEEK) return ''

  const date = new Date(`${startDate}T00:00:00Z`)
  if (Number.isNaN(date.getTime()) || date.toISOString().slice(0, 10) !== startDate) return ''
  date.setUTCDate(date.getUTCDate() + (week - 1) * 7)
  const first = date.toISOString().slice(0, 10)
  if (endDate && first > endDate) return ''
  date.setUTCDate(date.getUTCDate() + 6)
  const last = date.toISOString().slice(0, 10)
  return `${first} ~ ${endDate && endDate < last ? endDate : last}`
}

/** 由学期起始日期计算「今天」是第几周（1-based）；学期外/日期非法返回 null。
 * 从校历起始日开始，每七天为一周。
 * endDate（可选）为学期最后一天：当天仍属学期内，之后返回 null；
 * 超出 MAX_WEEK 支持范围同样返回 null（不夹取，避免学期结束后停留在最后一周）。 */
export function currentWeekForDate(startDate: string, today: Date = new Date(), endDate?: string): number | null {
  const start = new Date(`${startDate}T00:00:00`)
  if (Number.isNaN(start.getTime())) return null
  const todayUtc = Date.UTC(today.getFullYear(), today.getMonth(), today.getDate())
  const diffDays = Math.floor(
    (todayUtc - Date.UTC(start.getFullYear(), start.getMonth(), start.getDate())) / 86_400_000,
  )
  if (diffDays < 0) return null
  const week = Math.floor(diffDays / 7) + 1
  if (week > MAX_WEEK) return null
  if (endDate) {
    const end = new Date(`${endDate}T00:00:00`)
    if (!Number.isNaN(end.getTime()) && todayUtc > Date.UTC(end.getFullYear(), end.getMonth(), end.getDate())) {
      return null
    }
  }
  return week
}

/** 周次数组 → 紧凑显示文本（如 [1,2,3]→"1-3"、[1,3,5]→"1,3,5"、[2]→"2"）。 */
export function formatWeeksText(weeks: readonly number[] | undefined): string {
  if (!weeks || weeks.length === 0) return ''
  const sorted = [...new Set(weeks)].sort((a, b) => a - b)
  const parts: string[] = []
  let runStart = sorted[0]
  let prev = sorted[0]
  for (let i = 1; i <= sorted.length; i++) {
    const current = sorted[i]
    if (current === prev + 1) {
      prev = current
      continue
    }
    parts.push(runStart === prev ? `${runStart}` : `${runStart}-${prev}`)
    runStart = current
    prev = current
  }
  return parts.join(',')
}

/**
 * 判定周次集合的奇偶性：
 * - 纯奇数周返回 'odd'（单周）
 * - 纯偶数周返回 'even'（双周）
 * - 混合或空返回 null（全周/连续/其他）
 */
export function detectWeekParity(weeks: readonly number[] | undefined): 'odd' | 'even' | null {
  if (!weeks || weeks.length === 0) return null
  const unique = [...new Set(weeks)]
  if (unique.every((w) => w % 2 === 1)) return 'odd'
  if (unique.every((w) => w % 2 === 0)) return 'even'
  return null
}

/**
 * 合并同一节次簇（cluster）内属于同一教学班的多段安排。
 *
 * 背景：教务排课常将同一门课、同一教学班因教师轮换或周次中断拆分为多条 arrangement（例如
 * 现代分析测试技术 12117901 在周一 5-6 节包含 [1-2 16]、[3-4]、[5-6]、[7]... 共 7 段）。
 * 若不合并，课表网格会把 7 段安排视作 7 门不同课程垂直切片堆叠，产生严重截断与高度畸变。
 *
 * 合并规则：
 * - 针对同一天、同教学班课号（code，若无 code 则以 courseName 为标识）的条目合并；
 * - occupyWeek 取各段周次的并集并排序去重；
 * - occupyRoom 智能聚合：若地点相同则保留，若不同则提取非重复地点以 ' / ' 拼接；
 * - teacherAndCode 智能去重：提取不同教师姓名拼接；
 * - arrangementText 与 showText 以合并后的周次、节次、教室重新生成。
 */
export function consolidateSameClassArrangements<T extends {
  code: string
  courseName: string
  occupyDay: number
  occupyTime: number[]
  occupyWeek?: number[]
  teacherAndCode?: string
  arrangementText?: string
  occupyRoom?: string
  showText?: string
}>(courses: T[]): T[] {
  if (courses.length <= 1) return courses

  const groups = new Map<string, T[]>()
  for (const item of courses) {
    const key = item.code || item.courseName || 'unknown'
    const existing = groups.get(key)
    if (existing) {
      existing.push(item)
    } else {
      groups.set(key, [item])
    }
  }

  const result: T[] = []
  for (const group of groups.values()) {
    if (group.length === 1) {
      result.push(group[0])
      continue
    }

    const first = group[0]
    const allWeeks = [
      ...new Set(group.flatMap((g) => g.occupyWeek ?? [])),
    ].sort((a, b) => a - b)

    const allTimes = [
      ...new Set(group.flatMap((g) => g.occupyTime ?? [])),
    ].sort((a, b) => a - b)

    const rooms = [...new Set(group.map((g) => g.occupyRoom?.trim()).filter(Boolean))] as string[]
    const consolidatedRoom = rooms.join(' / ') || first.occupyRoom || ''

    const teacherStrings = group
      .map((g) => g.teacherAndCode?.trim())
      .filter(Boolean) as string[]
    const teacherNames = [
      ...new Set(
        teacherStrings.flatMap((t) =>
          t
            .split(/[,，、]/)
            .map((s) => s.replace(/\([^)]*\)$/g, '').trim())
            .filter(Boolean),
        ),
      ),
    ]
    const consolidatedTeacher =
      teacherNames.length > 0 ? teacherNames.join('、') : first.teacherAndCode || ''

    const weeksText = formatWeeksText(allWeeks)
    const timeSpan =
      allTimes.length === 0
        ? ''
        : allTimes.length === 1
          ? `第${allTimes[0]}节`
          : `第${allTimes[0]}-${allTimes[allTimes.length - 1]}节`

    const consolidatedArrangement = [
      weeksText ? `[${weeksText}周]` : '',
      `周${first.occupyDay}`,
      timeSpan,
      consolidatedRoom,
    ]
      .filter(Boolean)
      .join(' ')

    const consolidatedShowText = [
      consolidatedTeacher,
      `${first.courseName}(${first.code})`,
      consolidatedArrangement,
    ]
      .filter(Boolean)
      .join(' ')

    result.push({
      ...first,
      occupyWeek: allWeeks,
      occupyTime: allTimes,
      occupyRoom: consolidatedRoom,
      teacherAndCode: consolidatedTeacher,
      arrangementText: consolidatedArrangement,
      showText: consolidatedShowText,
    })
  }

  return result
}
