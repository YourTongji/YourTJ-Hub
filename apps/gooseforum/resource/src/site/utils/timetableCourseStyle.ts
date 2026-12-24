import { courseColorSlotFor, courseSlotVar } from './courseColors'

// 课程块配色：槽位色（OKLCH 等明度色板，见 courseColors.ts）与底色在 oklab 中混合。
// oklab 混合是向量缩放：与中性底色混合时色相不变；站点主题底色带色调时也不会像
// oklch 插值那样把所有课程拉向同一色相。
export function timetableCourseStyle(seed: string, custom = false): Record<string, string> {
  if (custom) {
    return {
      '--card-accent': 'var(--gf-color-base-content)',
      '--card-bg': 'color-mix(in oklab, var(--gf-color-base-200) 80%, var(--gf-color-base-100))',
      '--card-bg-hover': 'var(--gf-color-base-200)',
      '--card-border': 'var(--gf-color-line)',
      '--card-title': 'var(--gf-color-base-content)',
      '--card-sub': 'color-mix(in oklab, var(--gf-color-base-content) 70%, transparent)',
      backgroundColor: 'var(--card-bg)',
      borderColor: 'var(--card-border)',
      color: 'var(--card-title)',
    }
  }
  const slot = courseColorSlotFor(seed)
  const slotVar = courseSlotVar(slot)
  return {
    '--card-accent': `var(${slotVar})`,
    '--card-bg': `color-mix(in oklab, var(${slotVar}) 12%, var(--gf-color-base-100))`,
    '--card-bg-hover': `color-mix(in oklab, var(${slotVar}) 18%, var(--gf-color-base-100))`,
    '--card-border': `color-mix(in oklab, var(${slotVar}) 22%, transparent)`,
    // 标题/次级文字混入正文色：按当前色板计算，标题对淡底对比度浅/深主题均 >9:1。
    '--card-title': `color-mix(in oklab, var(${slotVar}) 45%, var(--gf-color-base-content))`,
    '--card-sub': `color-mix(in oklab, var(${slotVar}) 25%, var(--gf-color-base-content))`,
    '--card-badge-bg': `color-mix(in oklab, var(${slotVar}) 12%, transparent)`,
    backgroundColor: 'var(--card-bg)',
    borderColor: 'var(--card-border)',
    color: 'var(--card-title)',
  }
}
