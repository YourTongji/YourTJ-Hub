import { describe, expect, test } from 'vitest'

import { computeRowHeights, fitRowMetrics, interactiveRowMetrics, type GridLayout } from '../src/site/utils/timetableGrid'
import type { PkCourseOnTable } from '../src/site/types/pk'

function course(code: string): PkCourseOnTable {
  return { code, courseName: code, showText: code, occupyTime: [1], occupyDay: 1, occupyWeek: [1], teacherAndCode: '', arrangementText: '', occupyRoom: '' }
}

/** 11 节空表；第 1 节周一叠放 3 门课（冲突），撑高首行。 */
function grid(): GridLayout {
  const cellCourses = Array.from({ length: 11 }, () => Array.from({ length: 7 }, () => [] as PkCourseOnTable[]))
  cellCourses[0][0] = [course('A01'), course('B01'), course('C01')]
  return {
    cellCourses,
    cellSpans: Array.from({ length: 11 }, () => new Array(7).fill(1)),
    occupiedGrid: Array.from({ length: 11 }, () => new Array(7).fill(false)),
  }
}

const sum = (rows: number[]) => rows.reduce((a, b) => a + b, 0)

describe('fitRowMetrics', () => {
  test('自然高度放得下时原样返回，不拉伸', () => {
    const base = interactiveRowMetrics(false)
    expect(fitRowMetrics(grid(), base, 5000, 38)).toBe(base)
  })

  test('按比例压缩到预算内，叠放卡片同步缩小', () => {
    const base = interactiveRowMetrics(false)
    const natural = sum(computeRowHeights(grid(), base))
    const budget = Math.floor(natural * 0.8)
    const fitted = fitRowMetrics(grid(), base, budget, 38)
    expect(sum(computeRowHeights(grid(), fitted))).toBeLessThanOrEqual(budget)
    expect(fitted.baseH).toBeLessThan(base.baseH)
    expect(fitted.multiCardH).toBeLessThan(base.multiCardH)
  })

  test('预算过小时停在下限，由面板内滚动兜底', () => {
    const fitted = fitRowMetrics(grid(), interactiveRowMetrics(false), 100, 38)
    expect(fitted.baseH).toBe(38)
  })
})
