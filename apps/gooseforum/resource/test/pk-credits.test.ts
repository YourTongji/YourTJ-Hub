import { expect, test } from 'vitest'
import { creditStatsByNature } from '@/site/utils/pkCredits'

test('one bucket per course, using the first non-blank nature even when it is unfamiliar', () => {
  const stats = creditStatsByNature([
    { courseNature: [' ', ' 专业必修 ', '通识必修'], credit: 3 },
    { courseNature: ['专业选修课', '专业必修'], credit: 2.25 },
    { courseNature: ['专业课选修'], credit: 1 },
    { courseNature: ['通识必修'], credit: 1.5 },
    { courseNature: ['通识选修课'], credit: 0.5 },
    { courseNature: ['科学探索与生命关怀'], credit: 1 },
    { courseNature: ['新标签', '专业必修'], credit: 2 },
    { courseNature: [], credit: 0.5 },
    { credit: 1 },
  ])
  expect(stats.byNature).toEqual({
    majorRequired: 3, majorElective: 3.25, generalRequired: 1.5,
    generalElective: 1.5, other: 3.5,
  })
  expect(stats.total).toBe(12.75)
  expect(Object.values(stats.byNature).reduce((a, b) => a + b, 0)).toBe(stats.total)
})

test('preserves fractional credits and counts only exact nature aliases', () => {
  const courses = ['通识选修', '通识选修课', '专业选修', '非专业选修', 'toString']
    .map((label, index) => ({ courseNature: [label], credit: (index + 1) / 10 }))
  const stats = creditStatsByNature([...courses, { credit: NaN }, { credit: Infinity }])
  expect(stats.byNature.generalElective).toBe(0.3)
  expect(stats.byNature.majorElective).toBe(0.3)
  expect(stats.byNature.other).toBe(0.9)
  expect(stats.total).toBe(1.5)
  expect(creditStatsByNature([]).total).toBe(0)
})
