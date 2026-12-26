import { h } from 'vue'
import { createBrowserApp } from './create-app'
import CourseCatalogPage from '../../../src/site/pages/CourseCatalogPage.vue'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import type { CourseSummaryPayload, LayoutPayload } from '@gooseforum/client'
import '../../../src/styles/resource.css'

await setLocale('zh')
document.documentElement.dataset.theme = 'gf-light'
const course = (id: number, name: string): CourseSummaryPayload => ({
  id, name, primaryCode: `CS${id}`, department: '软件学院', creditX10: 30, teacherName: '老师',
})
createBrowserApp({
  render: () => h(CourseCatalogPage, {
    layout: { viewer: { id: 9, username: 'student', isAuthenticated: true } } as LayoutPayload,
    pageUrl: '/courses',
    props: {
      query: { page: 1, size: 20 },
      courses: [course(101, '合成课程 A'), course(102, '合成课程 B')],
      departments: [], terms: [], campuses: [],
      pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' },
      bookmarkedCourseIDs: [],
    },
  }),
}).directive('content-enhancements', {}).use(i18n).mount('#app')
