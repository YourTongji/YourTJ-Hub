import { h } from 'vue'
import { i18n, setLocale } from '@/runtime/i18n'
import { applyThemeTemporary } from '@/runtime/site-theme'
import CourseDetailPage from '@/site/pages/CourseDetailPage.vue'
import '@/styles/resource.css'
import { createBrowserApp } from './create-app'

await setLocale('zh')
applyThemeTemporary('gf-light')
const reactionTest = new URLSearchParams(window.location.search).get('reactionTest') === '1'
createBrowserApp({
  render: () => h(CourseDetailPage, {
    layout: { viewer: { id: reactionTest ? 42 : 0, isAuthenticated: reactionTest } } as any,
    props: {
      course: {
        id: 42, primaryCode: 'TEST', name: '课评筛选测试', department: '测试院系',
        creditX10: 20, reviewCount: 3, offerings: [{ id: 902, termCode: '2026-2027-1', classCode: '02' }],
      },
    } as any,
  }),
}).directive('code-highlight', {}).directive('content-enhancements', {}).directive('math-render', {}).use(i18n).mount('#app')
