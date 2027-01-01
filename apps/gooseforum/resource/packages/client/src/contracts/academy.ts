import type { components, operations } from '../gen/openapi.js'

export type AcademyQuery = NonNullable<operations['academyCourses']['parameters']['query']>
export type AcademyReviewQuery = NonNullable<operations['academyReviews']['parameters']['query']>
export type AcademyCourse = components['schemas']['AcademyResult']
export type AcademyClass = components['schemas']['AcademyClass']
export type AcademyOption = components['schemas']['AcademyOption']
export type AcademyPage = components['schemas']['AcademyPage']
export type AcademySelection = components['schemas']['AcademySelection']
export type AcademyStats = components['schemas']['AcademyStats']
