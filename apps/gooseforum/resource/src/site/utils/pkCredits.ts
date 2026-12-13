import type { PkStagedCourse } from '@/site/types/pk'

type CourseCredit = Pick<PkStagedCourse, 'credit' | 'courseNature'>

function emptyBreakdown() {
  return { majorRequired: 0, majorElective: 0, generalRequired: 0, generalElective: 0, other: 0 }
}

export type CreditsByNature = ReturnType<typeof emptyBreakdown>

function bucket(natures: string[] = []): keyof CreditsByNature {
  // Match the first non-empty label, like the course picker. A later label
  // cannot override an unknown first one or make the same course count twice.
  switch (natures.find(label => label.trim())?.trim()) {
    case '专业必修':
    case '专业必修课':
      return 'majorRequired'
    case '专业选修':
    case '专业选修课':
    case '专业课选修':
      return 'majorElective'
    case '通识必修':
    case '通识必修课':
      return 'generalRequired'
    // The four named general electives follow pkservice.OPTIONAL_LABEL_NAMES.
    case '通识选修':
    case '通识选修课':
    case '人文经典与审美素养':
    case '工程能力与创新思维':
    case '社会发展与国际视野':
    case '科学探索与生命关怀':
      return 'generalElective'
    default:
      return 'other'
  }
}

// Remove floating-point addition noise only after summing. Do not round
// individual courses to tenths: the plan can contain quarter credits.
function clean(value: number) {
  return Number(value.toPrecision(14))
}

export function creditStatsByNature(courses: readonly CourseCredit[]) {
  const byNature = emptyBreakdown()
  for (const course of courses) {
    if (Number.isFinite(course.credit)) byNature[bucket(course.courseNature)] += course.credit
  }
  for (const key of Object.keys(byNature) as (keyof CreditsByNature)[]) {
    byNature[key] = clean(byNature[key])
  }
  return { byNature, total: clean(Object.values(byNature).reduce((sum, credit) => sum + credit, 0)) }
}
